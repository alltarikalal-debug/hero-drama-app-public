import 'package:drama_now/presentation/drama/widgets/player/caption_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Arabic script detection', () {
    expect(isArabicScript('مرحبا بالعالم'), true);
    expect(isArabicScript('Hello'), false);
  });

  testWidgets('long Arabic cue is RTL, wraps and does not overflow a phone screen', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const cue =
        'هذا سطر ترجمة طويل جدا يجب أن ينتقل إلى عدة أسطر داخل الشاشة دون أن يتم قصه أو خروجه عن الحدود المسموح بها في الفيديو';
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(body: Stack(children: [Positioned.fill(child: CaptionOverlay(text: cue, fontSize: 18))])),
    ));
    final text = t.widget<Text>(find.text(cue));
    expect(text.textDirection, TextDirection.rtl);
    expect(text.style!.fontFamily, 'NotoNaskhArabic');
    expect(t.takeException(), isNull);
    final box = t.getRect(find.text(cue));
    expect(box.left, greaterThanOrEqualTo(0));
    expect(box.right, lessThanOrEqualTo(360));
    expect(box.height, greaterThan(40)); // wrapped onto several lines
  });
}
