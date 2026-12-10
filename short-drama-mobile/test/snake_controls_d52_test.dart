// D52, the five snake control sites. Four of the five have no literal of their
// own - they take their size from a parent - and none of them had a name a
// screen reader could say. The fix is a semantics label on each and a 48 dp hit
// box on the help button, which was the only one under the minimum.
//
// The labels are read back from the semantics tree, not from the source, and
// the frames are written for both scales so the boxes can be looked at.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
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

Widget _app(double scale) => Sizer(
      builder: (context, _, __) => MediaQuery(
        data: MediaQueryData(size: _viewport, textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(
            key: _key,
            child: const SnakeScreen(seed: 7),
          ),
        ),
      ),
    );

void main() {
  setUpAll(() async {
    await loadRenderFonts();
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('snake controls are named and sized at ${scale}x', (t) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      SnakeScreen.animate = false;
      addTearDown(() => SnakeScreen.animate = true);
      t.view.physicalSize = _viewport;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);

      final handle = t.ensureSemantics();
      await t.pumpWidget(ProviderScope(child: _app(scale)));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }

      for (final label in const [
        'Close game',
        'Pause',
        'Game board, swipe to steer',
        'Direction pad, drag to steer',
        'How to play',
      ]) {
        final f = find.bySemanticsLabel(label);
        expect(f, findsOneWidget,
            reason: 'D52: no semantics node says "$label" at ${scale}x');
        final rect = t.getRect(f.first);
        // ignore: avoid_print
        print('D52 snake ${scale}x "$label": '
            '${rect.width.toStringAsFixed(1)}x${rect.height.toStringAsFixed(1)}'
            ' at (${rect.left.toStringAsFixed(1)},'
            '${rect.top.toStringAsFixed(1)})');
      }

      // The chrome honours the user's scale: no 1.4 cap, and the level is on
      // screen at every scale instead of vanishing in compact mode. Above 1.5x
      // the ambient event name leaves the row and the level stays (Main,
      // 15:25), so the node to measure is the level itself, never the old
      // joined string.
      final sub = find.text('Lv 1');
      expect(sub, findsOneWidget,
          reason: 'the level is missing at ${scale}x, which is the compact '
              'mode dropping text again');
      if (scale < 1.5) {
        expect(find.text('FESTIVE'), findsOneWidget,
            reason: 'at 1x the row keeps both facts, as two separate nodes');
      } else {
        expect(find.text('FESTIVE'), findsNothing,
            reason: 'above 1.5x the ambient fact leaves the row');
      }
      final subPara = t.renderObject<RenderParagraph>(sub);
      // ignore: avoid_print
      print('D52 snake ${scale}x subtitle '
          '${subPara.size.width.toStringAsFixed(1)}x'
          '${subPara.size.height.toStringAsFixed(1)}');
      expect(subPara.size.height, greaterThan(11.0 * scale * 0.9),
          reason: 'the subtitle is drawn at less than the scale asked for '
              '(${subPara.size.height} tall at ${scale}x)');
      // The title is chrome text too, and it must scale with the rest - except
      // where A3 takes the word off the screen. At 1.5x and above on a screen
      // under 360 wide the word leaves and the level subtitle stays: the toggle
      // at the bottom of the same screen already says "Snake", and the row is
      // 48 dp either way because the two buttons set its height. Verified
      // against frames at 320x568 at 1.0x (word present, row 88) and at 2.0x
      // (word absent, row 48, board 14 rows, pad reachable).
      // A3 used to take the word off the screen at 1.5x and above, which left
      // the header with a level number and nothing naming the screen (2.0
      // golden, 02:47). The property is now the stronger one: at every scale
      // the header names the screen, the name is painted at the scale the
      // setting asks for, and the level is still there beside it.
      final titleFinder = find.text('Snake');
      expect(titleFinder, findsOneWidget,
          reason: 'at ${scale}x on a ${_viewport.width.toInt()} wide screen the '
              'header does not name the screen at all');
      final title = t.renderObject<RenderParagraph>(titleFinder);
      expect(title.size.height, greaterThan(11.0 * scale * 0.9),
          reason: 'the screen name is ${title.size.height} tall at ${scale}x, '
              'under the 11 dp label size the header uses at a large scale');
      expect(find.textContaining('Lv'), findsOneWidget,
          reason: 'the level left the header at ${scale}x');
      // ignore: avoid_print
      print('D52 snake ${scale}x title height '
          '${title.size.height.toStringAsFixed(1)}');

      // The one size change: the help button was 44 and is now 48.
      final help = t.getSize(find.bySemanticsLabel('How to play').first);
      expect(help.width, greaterThanOrEqualTo(48.0),
          reason: 'the help hit box is ${help.width} wide, under 48');
      expect(help.height, greaterThanOrEqualTo(48.0),
          reason: 'the help hit box is ${help.height} tall, under 48');

      // The other four keep their sizes: 56 hit boxes, the board surface, and
      // the 112 pad.
      expect(t.getSize(find.bySemanticsLabel('Close game').first),
          const Size(56, 56));
      expect(t.getSize(find.bySemanticsLabel('Direction pad, drag to steer').first),
          const Size(112, 112));
      final board = t.getSize(find.bySemanticsLabel('Game board, swipe to steer').first);
      // The board's pixel size moves with the chrome, so the property worth
      // holding is the grid: 17 columns of square cells, and at least
      // kSnakeMinRows rows of them. The board's own rect is printed above.
      final cell = board.width / 17;
      final rows = (board.height / cell).floor();
      // ignore: avoid_print
      print('D52 snake ${scale}x board grid: cell '
          '${cell.toStringAsFixed(2)}, rows $rows (minimum $kSnakeMinRows)');
      expect(rows, greaterThanOrEqualTo(kSnakeMinRows),
          reason: 'the board holds $rows rows at ${scale}x, under the '
              '$kSnakeMinRows minimum: the chrome took the room the grid '
              'needs');

      // Frames are a capture aid, not the assertion: write them where the
      // machine allows (FRAMES_DIR, else the system temp dir) and carry on
      // with the measurement if it cannot write at all. A hard-coded
      // /downloads made these tests fail on any other machine with
      // "Creation failed, path = '/downloads' (OS Error: Permission denied)".
      Directory? dir;
      try {
        dir = Directory(Platform.environment['FRAMES_DIR'] ??
            '${Directory.systemTemp.path}/snake-frames')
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
          File('${dir!.path}/snake_${scale == 1.0 ? '1x' : '2x'}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });

      }
      handle.dispose();
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }
}
