import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/render_fonts.dart';

/// Which family actually carries Chinese glyphs in this environment.
void main() {
  setUpAll(loadRenderFonts);

  testWidgets('cjk families', (t) async {
    t.view.physicalSize = const Size(420, 260);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('全部 default',
                style: TextStyle(fontSize: 26, color: Colors.white)),
            // The bundled CJK stand-in is a subset with Chinese glyphs only,
            // so a Latin word in that family alone can never render: it paints
            // notdef boxes and the frame then carries them. The app's own
            // fallback list is what a phone does, so the line asks for the same
            // thing the app does - CJK face first, Inter behind it.
            Text('全部 Noto',
                style: TextStyle(
                    fontSize: 26,
                    color: Colors.white,
                    fontFamily: 'Noto Sans SC',
                    fontFamilyFallback: ['Inter'])),
            Text('全部 Inter',
                style: TextStyle(
                    fontSize: 26, color: Colors.white, fontFamily: 'Inter')),
            Text('全部 fallback',
                style: TextStyle(
                    fontSize: 26,
                    color: Colors.white,
                    fontFamily: 'Inter',
                    fontFamilyFallback: ['Noto Sans SC'])),
          ]),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/visual/cjk_families.png'));
  });
}
