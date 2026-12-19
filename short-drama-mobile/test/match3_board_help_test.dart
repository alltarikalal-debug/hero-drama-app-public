// D52, match3. The board was the only control on the screen and it had no
// name, and at 200% it paid 82 dp a side for a four-rule hint line: 288.8x325.3
// at 100% against 206.6x232.8 at 200%, because the hint grew from 42 dp to
// 135 dp tall.
//
// The hint is one instruction now and the rules live behind a help button with
// the same pattern as the snake screen's. The board is the same size at both
// scales, which is what this test holds it to.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _viewport = Size(320, 568);
final _key = GlobalKey();
Size? _boardAt100;

Future<void> _mount(WidgetTester t, double scale) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  t.view.physicalSize = _viewport;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(ProviderScope(
    child: Sizer(
      builder: (context, _, __) => MediaQuery(
        data: MediaQueryData(size: _viewport, textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(key: _key, child: const Match3Screen()),
        ),
      ),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    await loadRenderFonts();
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('match3 board and help at ${scale}x', (t) async {
      final handle = t.ensureSemantics();
      await _mount(t, scale);

      final board = find.bySemanticsLabel('Game board, tap two tiles to swap');
      expect(board, findsOneWidget,
          reason: 'the board has no name at ${scale}x');
      final rect = t.getRect(board.first);
      // ignore: avoid_print
      print('match3 ${scale}x board '
          '${rect.width.toStringAsFixed(1)}x${rect.height.toStringAsFixed(1)}');
      _boardAt100 ??= rect.size;
      if (scale == 2.0) {
        final before = _boardAt100!;
        expect((rect.width - before.width).abs(), lessThanOrEqualTo(6.0),
            reason: 'the board is ${rect.width} wide at 200% against '
                '${before.width} at 100%: it is still paying for text');
        expect((rect.height - before.height).abs(), lessThanOrEqualTo(6.0),
            reason: 'the board is ${rect.height} tall at 200% against '
                '${before.height} at 100%: it is still paying for text');
      }

      final hint = find.text('Tap two tiles to swap');
      expect(hint, findsOneWidget,
          reason: 'the hint is not the short instruction at ${scale}x');
      final help = find.bySemanticsLabel('How to play');
      expect(help, findsOneWidget,
          reason: 'no help button carries the rules at ${scale}x');
      expect(t.getSize(help.first).width, greaterThanOrEqualTo(48.0));

      // The board's background is an Image.asset and decodes asynchronously.
      // A capture taken before it lands paints flat maroon - which is what the
      // first version of this test photographed, and it looked exactly like the
      // art being missing at 100%. Precache it inside runAsync, then pump a
      // frame, so the picture is of the screen and not of the decode.
      await t.runAsync(() async {
        await precacheImage(
            const AssetImage('assets/games/match3/board_bg.webp'),
            t.element(find.byType(Match3Screen)));
      });
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }

      // Frames are a capture aid, not the assertion: write them where the
      // machine allows (FRAMES_DIR, else the system temp dir) and carry on
      // with the measurement if it cannot write at all. A hard-coded
      // /downloads made these tests fail on any other machine with
      // "Creation failed, path = '/downloads' (OS Error: Permission denied)".
      Directory? dir;
      try {
        dir = Directory(Platform.environment['FRAMES_DIR'] ??
            '${Directory.systemTemp.path}/match3-frames')
          ..createSync(recursive: true);
      } catch (e) {
        // ignore: avoid_print
        print('frames: not written ($e)');
      }
      if (dir != null) {
        final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(_key));
        await t.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: 2.0);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          File('${dir!.path}/match3_${scale == 1.0 ? '1x' : '2x'}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });

      }
      handle.dispose();
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }
}
