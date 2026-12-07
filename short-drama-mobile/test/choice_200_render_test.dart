// ignore_for_file: avoid_print  // these render tests print progress to the CI log on purpose
// The character chooser at 320 and 412, 100% and 200% text: the header, the
// card and the continue control have to fit, and every control a user needs to
// leave the screen has to be 48 dp.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/presentation/character/character_choice_screen.dart';
import 'package:drama_now/presentation/character/widgets/character_peek.dart';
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

void _box(WidgetTester t, String tag, String name, Finder f) {
  if (f.evaluate().isEmpty) {
    print('CHOICE $tag $name MISSING');
    return;
  }
  final r = f.first.evaluate().first.renderObject as RenderBox;
  final o = r.localToGlobal(Offset.zero);
  print('CHOICE $tag $name ${r.size.width.toStringAsFixed(1)}x'
      '${r.size.height.toStringAsFixed(1)} at '
      'x${o.dx.toStringAsFixed(1)}..${(o.dx + r.size.width).toStringAsFixed(1)} '
      'y${o.dy.toStringAsFixed(1)}..${(o.dy + r.size.height).toStringAsFixed(1)}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => loadRenderFonts());

  // Burn one render before measuring: google_fonts resolves the theme's
  // families on first use, so the first frame of a run can paint notdef boxes
  // and its measured widths are then garbage.
  testWidgets('warm', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    late CharacterService svc;
    await t.runAsync(() async {
      svc = CharacterService();
      await svc.ready;
    });
    await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
      value: svc,
      child: Sizer(builder: (_, __, ___) => MaterialApp(
        theme: AppTheme.darkTheme,
        home: const CharacterChoiceScreen(),
      )),
    ));
    await t.pump(const Duration(milliseconds: 300));
    t.takeException();
  });

  for (final c in const [(320.0, 640.0, 1.0), (412.0, 892.0, 1.0), (320.0, 568.0, 2.0)]) {
    final w = c.$1;
    final h = c.$2;
    final scale = c.$3;
    final tag = '${w.toInt()}x${h.toInt()}_${scale.toStringAsFixed(1)}';
    testWidgets('chooser $tag', (t) async {
      t.view.physicalSize = Size(w, h);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      FlutterError.onError = (d) {
        final t = d.toString().split('\n');
        print('CHOICE $tag ERR ${t.take(14).join(' | ')}');
      };
      SharedPreferences.setMockInitialValues({});
      late CharacterService svc;
      await t.runAsync(() async {
        svc = CharacterService();
        await svc.ready;
      });
      final k = GlobalKey();
      final log = <String>[];
      await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
        value: svc,
        child: Sizer(builder: (_, __, ___) => MediaQuery(
          data: MediaQueryData(size: Size(w, h), textScaler: TextScaler.linear(scale)),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.darkTheme,
            home: RepaintBoundary(key: k, child: const CharacterChoiceScreen()),
            onGenerateRoute: (s) {
              log.add(s.name ?? '');
              return MaterialPageRoute(
                  settings: s, builder: (_) => const Scaffold(body: Text('home')));
            },
          ),
        )),
      ));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      // Let the art decode: a pumped frame shows the rain and the poster
      // background while the character stills are still coming in, and a
      // frame with an empty card reads as a layout defect.
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
      await t.pump(const Duration(milliseconds: 200));
      for (final e in t.allRenderObjects.whereType<RenderParagraph>()) {
        final txt = e.text.toPlainText();
        final box = e.localToGlobal(Offset.zero) & e.size;
        print('CHOICE $tag text "$txt" ${box.width.toStringAsFixed(1)}x'
            '${box.height.toStringAsFixed(1)} x${box.left.toStringAsFixed(1)}..'
            '${box.right.toStringAsFixed(1)} y${box.top.toStringAsFixed(1)}..'
            '${box.bottom.toStringAsFixed(1)} fs=${e.text.style?.fontSize} '
            'exceeded=${e.didExceedMaxLines}');
      }
      _box(t, tag, 'back', find.descendant(
          of: find.byType(SmartBackButton), matching: find.byType(IconButton)));
      _box(t, tag, 'quiz', find.byKey(const Key('choice_quiz')));
      _box(t, tag, 'cta', find.byType(ElevatedButton));
      _box(t, tag, 'classicText', find.widgetWithText(TextButton, 'Classic mode (no companion)'));
      _box(t, tag, 'page', find.byType(PageView));
      print('CHOICE $tag exception=${t.takeException()}');
      await _shot(t, k, '/tmp/choice_$tag.png');
      // The card has to be reachable: scroll the body to its end and shoot
      // again, so the frame shows the bottom of the card and the pinned
      // continue control together.
      final sc = find.byType(CustomScrollView);
      if (sc.evaluate().isNotEmpty) {
        await t.drag(sc.first, const Offset(0, -600));
        await t.pump(const Duration(milliseconds: 100));
        await t.drag(sc.first, const Offset(0, -600));
        await t.pump(const Duration(milliseconds: 300));
        await _shot(t, k, '/tmp/choice_${tag}_scrolled.png');
        _box(t, tag, 'pageScrolled', find.byType(PageView));
      }
      // Last, because it navigates: does the back control's 48 box take a tap
      // 2dp inside its edge, outside the 40dp visual box? That is what decides
      // whether the target meets the floor or only looks like it does.
      log.clear();
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
        value: svc,
        child: Sizer(builder: (_, __, ___) => MaterialApp(
          theme: AppTheme.darkTheme,
          home: const CharacterChoiceScreen(),
          onGenerateRoute: (s) {
            log.add(s.name ?? '');
            return MaterialPageRoute(
                settings: s, builder: (_) => const Scaffold(body: Text('home')));
          },
        )),
      ));
      await t.pump(const Duration(milliseconds: 200));
      final br = t.getRect(find
          .descendant(
              of: find.byType(SmartBackButton),
              matching: find.byType(IconButton))
          .first);
      await t.tapAt(Offset(br.left + 2, br.center.dy));
      await t.pump(const Duration(milliseconds: 200));
      print('CHOICE $tag backRingTap 2dp_inside_48 popppedTo=${log.join(",")}');
    }, timeout: const Timeout(Duration(seconds: 180)));
  }
}
