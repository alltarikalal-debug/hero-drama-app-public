// ignore_for_file: avoid_print  // these render tests print progress to the CI log on purpose
// The four Arena screens at 320 and 412, 100% and 200% text: header control
// sizes, every label box, and any RenderFlex overflow Flutter asserts.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:drama_now/presentation/arena/arena_screen.dart';
import 'package:drama_now/presentation/arena/arena_social_screen.dart';
import 'package:drama_now/services/arena/arena_repository.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';

import 'support/render_fonts.dart';

Future<void> _shot(WidgetTester t, GlobalKey k, String path) async {
  await t.runAsync(() async {
    final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(d!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => loadRenderFonts());
  setUp(() => HeroConfig.apply(null));

  const sizes = [
    (320.0, 640.0, 1.0),
    (412.0, 892.0, 1.0),
    (320.0, 568.0, 2.0),
    (360.0, 640.0, 2.0),
    (412.0, 915.0, 2.0),
  ];

  Future<void> run(WidgetTester t, String name, Widget Function() build) async {
    SharedPreferences.setMockInitialValues({});
    late CharacterService svc;
    await t.runAsync(() async {
      svc = CharacterService();
      await svc.ready;
    });
    for (final s in sizes) {
      final w = s.$1, h = s.$2, scale = s.$3;
      final tag = '${name}_${w.toInt()}x${h.toInt()}_${scale.toStringAsFixed(1)}';
      t.view.physicalSize = Size(w, h);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      FlutterError.onError = (d) {
        final lines = d.toString().split('\n');
        print('ARENA $tag ERR ${lines.take(6).join(' | ')}');
      };
      final k = GlobalKey();
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
        value: svc,
        child: Sizer(builder: (_, __, ___) => MediaQuery(
          data: MediaQueryData(size: Size(w, h), textScaler: TextScaler.linear(scale)),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.darkTheme,
            home: RepaintBoundary(key: k, child: build()),
          ),
        )),
      ));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
      await t.pump(const Duration(milliseconds: 200));
      // Header controls: every IconButton box, and the glyph inside it.
      for (final ib in t.widgetList<IconButton>(find.byType(IconButton))) {
        final f = find.byWidget(ib);
        if (f.evaluate().isEmpty) continue;
        final r = t.getRect(f);
        final icon = find.descendant(of: f, matching: find.byType(Icon));
        final ir = icon.evaluate().isEmpty ? null : t.getRect(icon.first);
        print('ARENA $tag button ${ib.key ?? ib.tooltip} '
            'box=${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)} '
            'at x${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
            'y${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)} '
            'glyph=${ir == null ? "-" : "${ir.width.toStringAsFixed(1)}x${ir.height.toStringAsFixed(1)}"}');
      }
      for (final e in t.allRenderObjects.whereType<RenderParagraph>()) {
        final txt = e.text.toPlainText();
        if (txt.trim().isEmpty) continue;
        final box = e.localToGlobal(Offset.zero) & e.size;
        print('ARENA $tag text "$txt" ${box.width.toStringAsFixed(1)}x'
            '${box.height.toStringAsFixed(1)} x${box.left.toStringAsFixed(1)}..'
            '${box.right.toStringAsFixed(1)} y${box.top.toStringAsFixed(1)}..'
            '${box.bottom.toStringAsFixed(1)} fs=${e.text.style?.fontSize} '
            'exceeded=${e.didExceedMaxLines}');
      }
      final cta = find.byKey(const ValueKey('arena-match-watch'));
      if (cta.evaluate().isNotEmpty) {
        final r = t.getRect(cta.first);
        print('ARENA $tag cta ${r.width.toStringAsFixed(1)}x'
            '${r.height.toStringAsFixed(1)} at y${r.top.toStringAsFixed(1)}..'
            '${r.bottom.toStringAsFixed(1)} in viewport $h');
      }
      final enter = find.byKey(const ValueKey('arena-enter-lobby'));
      if (enter.evaluate().isNotEmpty) {
        final r = t.getRect(enter);
        print('ARENA $tag enter ${r.width.toStringAsFixed(1)}x'
            '${r.height.toStringAsFixed(1)} at ${r.left.toStringAsFixed(1)},'
            '${r.top.toStringAsFixed(1)}');
      }
      print('ARENA $tag exception=${t.takeException()}');
      await _shot(t, k, '/tmp/arena_$tag.png');
      // The hub is a scroll view: what sits below the fold is not laid out
      // until it is scrolled to, so an overflow there is invisible in the
      // first frame. Drag to the end and look again.
      final sc = find.byType(Scrollable).evaluate().isNotEmpty
          ? find.byType(Scrollable).first
          : null;
      if (sc != null) {
        await t.drag(sc, const Offset(0, -700));
        await t.pump(const Duration(milliseconds: 120));
        await t.drag(sc, const Offset(0, -700));
        // The rows and cards reveal on a stagger of up to ~1.5s. Pumping less
        // than that photographs them at opacity 0 and the frame reads as an
        // empty screen, which is a harness artifact, not a defect.
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 250));
        }
        final c2 = find.byKey(const ValueKey('arena-match-watch'));
        if (c2.evaluate().isNotEmpty) {
          final r = t.getRect(c2.first);
          print('ARENA $tag ctaScrolled y${r.top.toStringAsFixed(1)}..'
              '${r.bottom.toStringAsFixed(1)} in viewport $h');
        }
        print('ARENA $tag scrolled exception=${t.takeException()}');
        await _shot(t, k, '/tmp/arena_${tag}_scrolled.png');
      }
      FlutterError.onError = FlutterError.presentError;
    }
  }

  testWidgets('hub', (t) async {
    await run(t, 'hub', () => ArenaScreen(repository: LocalArenaRepository()));
  }, timeout: const Timeout(Duration(seconds: 240)));

  testWidgets('lobby', (t) async {
    await run(t, 'lobby', () => ArenaLobbyScreen(now: () => DateTime(2026, 12, 5, 12)));
  }, timeout: const Timeout(Duration(seconds: 240)));

  testWidgets('match', (t) async {
    await run(t, 'match', () => const ArenaMatchScreen(
        opponentName: 'Yassine', opponentPower: 168, round: 1,
        modeTitle: 'Challenge', modeId: 'challenge'));
  }, timeout: const Timeout(Duration(seconds: 240)));

  testWidgets('social', (t) async {
    await run(t, 'social', () => ArenaSocialScreen(now: DateTime(2026, 12, 5, 12)));
  }, timeout: const Timeout(Duration(seconds: 240)));
}
