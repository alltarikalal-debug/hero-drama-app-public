import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' as ui;
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> shot(WidgetTester t, GlobalKey k, String path) async {
  await t.runAsync(() async {
    final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(d!.buffer.asUint8List());
  });
}

void main() {
  SharedPreferences.setMockInitialValues({});
  testWidgets('render match3 and snake', (t) async {
    t.view.physicalSize = const Size(540, 1170);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final e in {'match3': const Match3Screen(), 'snake': const SnakeScreen()}.entries) {
      final k = GlobalKey();
      await t.pumpWidget(MaterialApp(home: Scaffold(body: RepaintBoundary(key: k, child: e.value))));
      await t.pump(const Duration(milliseconds: 300));
      await shot(t, k, '/tmp/shot_${e.key}.png');
      expect(t.takeException(), isNull);
    }
  });
}
