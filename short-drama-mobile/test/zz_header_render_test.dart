import 'dart:io';
import 'dart:ui' as ui;

import 'package:drama_now/services/user_provider.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/app_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

Future<void> _font(String family, String path) async {
  final l = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await l.load();
}

void main() {
  testWidgets('header render', (t) async {
    final icons = Platform.environment['ICON_FONT'] ??
        '${Platform.environment['HOME']}/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    await _font('MaterialIcons', icons);
    await _font('Roboto', 'assets/fonts/Inter-Bold.ttf');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    t.view.physicalSize = const Size(1080, 260);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => UserProvider())],
      child: Sizer(
        builder: (c, o, ty) => MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: const SizedBox(
                  width: 360, height: 80, child: AppHeader(includeTopSafeArea: false)),
            ),
          ),
        ),
      ),
    ));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await t.pump(const Duration(milliseconds: 300));
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/header_render.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });
}
