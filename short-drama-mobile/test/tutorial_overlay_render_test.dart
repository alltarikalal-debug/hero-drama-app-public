import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/drama/widgets/player_tutorial_overlay.dart';
import 'package:drama_now/theme/app_theme.dart';

import 'support/render_fonts.dart';

Future<void> _shot(WidgetTester t, GlobalKey k, String path) async {
  final b = k.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = await b.toImage(pixelRatio: 2);
  final d = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(d!.buffer.asUint8List());
}

Widget _harness(Size size, double scale, GlobalKey key) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        // The app's own theme, not a bare dark one: a bare theme paints
        // Material's default purple button, which is not the app's button and
        // made a frame that misreported the screen.
        theme: AppTheme.darkTheme,
        home: MediaQuery(
          data: MediaQueryData(
              size: size,
              devicePixelRatio: 1.0,
              textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(children: [
              const Positioned.fill(child: ColoredBox(color: Color(0xFF3B2E1C))),
              // The caption the player used to leave on screen behind the
              // overlay, at roughly where it sits.
              Positioned(
                left: 16,
                right: 16,
                top: size.height * 0.40,
                child: const Text(
                  'Demo subtitles: this is where the series subtitles appear',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
              PlayerTutorialOverlay(onDismiss: () {}),
            ]),
          ),
        ),
      ),
    );

void main() {
  setUpAll(() async => loadRenderFonts());

  for (final c in [
    [const Size(320, 568), 2.0, '320x568_2.0'],
    [const Size(320, 640), 1.0, '320x640_1.0'],
    [const Size(360, 640), 2.0, '360x640_2.0'],
    [const Size(412, 892), 2.0, '412x892_2.0'],
  ]) {
    final size = c[0] as Size;
    final scale = c[1] as double;
    final tag = c[2] as String;
    testWidgets('tutorial $tag', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(_harness(size, scale, key));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final ex = tester.takeException();
      final got = find.text('Got it');
      final found = got.evaluate().isNotEmpty;
      String where = 'missing';
      bool inView = false;
      if (found) {
        final r = tester.getRect(got.first);
        where = '${r.left.toStringAsFixed(1)},${r.top.toStringAsFixed(1)}..'
            '${r.right.toStringAsFixed(1)},${r.bottom.toStringAsFixed(1)}';
        inView = r.bottom <= size.height && r.top >= 0;
      }
      print('TUT $tag exception=$ex gotit=$where in_view=$inView');
      await _shot(tester, key, '/tmp/tutorial_${tag}_after.png');
    });
  }
}
