// Match3 game-over card in Chinese at 320: the score line kept the English
// word "Score" inside a Chinese sentence.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';

import 'support/render_fonts.dart';

Future<void> shot(WidgetTester t, GlobalKey k, String path) async {
  await t.runAsync(() async {
    final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(d!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => loadRenderFonts());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('match3_over_zh_320', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    ZT.code = 'zh';
    final k = GlobalKey();
    await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MaterialApp(
        debugShowCheckedModeBanner: false,
        // The app names no CJK fallback in these styles: on a phone the
        // platform supplies one. The theme carries the registered stand-in
        // here so the frame shows real words instead of notdef boxes.
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'Inter',
          fontFamilyFallback: const ['Noto Sans SC'],
        ),
        locale: const Locale('zh'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          ZT.sync(context);
          return child!;
        },
        home: Scaffold(body: RepaintBoundary(key: k, child: const Match3Screen(startMoves: 1))),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    final board = t.getRect(find.byType(AspectRatio));
    const cols = 8, rows = 9;
    Offset cell(int r, int c) => Offset(
        board.left + (c + 0.5) * board.width / cols,
        board.top + (r + 0.5) * board.height / rows);
    var over = false;
    for (var r = 0; r < rows && !over; r++) {
      for (var c = 0; c < cols && !over; c++) {
        await t.tapAt(cell(r, c));
        await t.pump(const Duration(milliseconds: 60));
        if (c + 1 < cols) {
          await t.tapAt(cell(r, c + 1));
        } else if (r + 1 < rows) {
          await t.tapAt(cell(r + 1, c));
        } else {
          continue;
        }
        for (var i = 0; i < 15 && !over; i++) {
          await t.pump(const Duration(milliseconds: 120));
          over = find.byKey(const Key('match3_play_again')).evaluate().isNotEmpty;
        }
      }
    }
    expect(over, isTrue, reason: 'match3 never reached game over');
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    for (final e in t.allRenderObjects.whereType<RenderParagraph>()) {
      final txt = e.text.toPlainText();
      if (txt.isEmpty) continue;
      final box = e.localToGlobal(Offset.zero) & e.size;
      print('M3 "$txt" x${box.left.toStringAsFixed(1)}..${box.right.toStringAsFixed(1)} '
          'y${box.top.toStringAsFixed(1)}..${box.bottom.toStringAsFixed(1)} '
          '(${box.width.toStringAsFixed(1)}x${box.height.toStringAsFixed(1)}) '
          'exceeded=${e.didExceedMaxLines}');
    }
    print('M3 exception=${t.takeException()}');
    await shot(t, k, '/tmp/match3_over_zh_320.png');
  }, timeout: const Timeout(Duration(seconds: 180)));
}
