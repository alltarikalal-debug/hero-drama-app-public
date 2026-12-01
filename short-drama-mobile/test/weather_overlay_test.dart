import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/weather_service.dart';
import 'package:drama_now/widgets/weather_overlay.dart';

void main() {
  test('overlay handles clouds, rain, storm only', () {
    expect(overlayHandles(WxKind.clouds), isTrue);
    expect(overlayHandles(WxKind.rain), isTrue);
    expect(overlayHandles(WxKind.storm), isTrue);
    expect(overlayHandles(WxKind.snow), isFalse);
    expect(overlayHandles(WxKind.sparks), isFalse);
  });

  test('every kind paints at several times without throwing', () {
    for (final k in [WxKind.clouds, WxKind.rain, WxKind.storm]) {
      for (final s in [0.0, 1.3, 3.5, 7.9]) {
        final rec = ui.PictureRecorder();
        final c = ui.Canvas(rec);
        WeatherOverlayPainter(kind: k, secs: s, env: 1, seed: 3)
            .paint(c, const ui.Size(360, 780));
        rec.endRecording();
      }
    }
  });

  test('lightning flashes only in storm timing and stays within 0..1', () {
    var maxF = 0.0;
    for (var i = 0; i < 400; i++) {
      final p = WeatherOverlayPainter(kind: WxKind.storm, secs: i / 50, env: 1, seed: 5);
      final (f, _, _) = p.lightning(const ui.Size(360, 780));
      expect(f, inInclusiveRange(0.0, 1.0));
      if (f > maxF) maxF = f;
    }
    expect(maxF, greaterThan(0.8));
  });
}
