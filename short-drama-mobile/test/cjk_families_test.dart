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
            // Every line names its own family and fallback. Nothing here may
            // depend on the harness's default or on the order faces were
            // registered: on 2026-12-05 one line's style changed and the
            // default-family line changed with it, which is the signature of
            // harness state a test does not control.
            //
            // Line 1 is the app's real configuration: Inter with the CJK face
            // behind it, so both scripts are real words.
            Text('全部 default',
                style: TextStyle(
                    fontSize: 26,
                    color: Colors.white,
                    fontFamily: 'Inter',
                    fontFamilyFallback: ['Noto Sans SC'])),
            // Line 2 is the same pair the other way round.
            Text('全部 Noto',
                style: TextStyle(
                    fontSize: 26,
                    color: Colors.white,
                    fontFamily: 'Noto Sans SC',
                    fontFamilyFallback: ['Inter'])),
            // Line 3 is a deliberate negative control: Chinese asked for in
            // Inter alone, which has no Chinese, so notdef is the correct and
            // expected result.
            Text('全部 Inter',
                style: TextStyle(
                    fontSize: 26, color: Colors.white, fontFamily: 'Inter')),
            // Line 4 is the other half of the control: Latin in the CJK face
            // alone, which carries no Latin.
            Text('全部 fallback',
                style: TextStyle(
                    fontSize: 26,
                    color: Colors.white,
                    fontFamily: 'Noto Sans SC')),
          ]),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/visual/cjk_families.png'));
  });
}
