// Defect 120: the share poster is designed at 320x480 and the dialog's default
// 40px inset leaves 240 on a 320-wide phone. A bare SizedBox was clamped to 240
// wide with the 480 height intact, so BoxFit.fill squashed the frame art to
// 0.75x across - correct at 412, visibly wrong at 320.
//
// This asserts the two things that were broken and that the fix must not break:
// the frame art keeps the poster's 2:3 proportions at 320, and the exported
// capture is still laid out at the designed 320x480.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/widgets/share_card.dart';

void main() {
  Future<void> open(WidgetTester t, double w) async {
    t.view.physicalSize = Size(w, w * 1.7);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: TextButton(
              onPressed: () => showShareCardDialog(ctx,
                  title: 'I Returned with the Wolf King Twins',
                  line: 'A line about the show'),
              child: const Text('share'),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('share'));
    await t.pumpAndSettle();
  }

  for (final w in const [320.0, 412.0]) {
    testWidgets('share poster keeps its proportions at ${w.toInt()}', (t) async {
      await open(t, w);

      final frame = t.getRect(find.byKey(const ValueKey('share-frame')));
      final aspect = frame.width / frame.height;
      // 320/480 = 0.6667. A 0.75x squash reads 0.5 at 320.
      expect(aspect, closeTo(320 / 480, 0.01),
          reason: 'the frame art must keep the poster shape at ${w.toInt()}, '
              'got ${frame.width.toStringAsFixed(1)}x${frame.height.toStringAsFixed(1)}');
      expect(frame.width, lessThanOrEqualTo(w),
          reason: 'the card must fit the dialog at ${w.toInt()}');

      // The capture itself stays the designed size: FittedBox scales what is
      // painted, not what the RepaintBoundary lays out, so toImage still gets
      // 320x480 times the pixel ratio. Read the layout size, not the global
      // rect - the rect is the scaled one.
      final card = t.renderObject<RenderBox>(find.byType(ShareCard)).size;
      expect(card.width, closeTo(320, 0.5));
      expect(card.height, closeTo(480, 0.5));
    });
  }
}
