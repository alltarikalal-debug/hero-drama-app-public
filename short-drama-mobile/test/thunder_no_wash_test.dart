import 'dart:ui' as ui;

import 'package:drama_now/services/weather_service.dart';
import 'package:drama_now/widgets/pack_weather_layer.dart';
import 'package:drama_now/widgets/weather_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The approved lightning is the light version with the grey already stripped.
/// While it is on screen the drawn storm must paint no wash and no bolt, or the
/// grey comes back behind the art.
Future<double> _meanLuminance({required bool wash}) async {
  const size = Size(200, 400);
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  // A light backdrop, like the app screen the weather sits over.
  canvas.drawRect(Offset.zero & size,
      Paint()..color = const Color(0xFFF4EFE6));
  WeatherOverlayPainter(
    kind: WxKind.storm,
    secs: 0.2,
    env: 1,
    seed: 3,
    wash: wash,
    drawnBolt: wash,
  ).paint(canvas, size);
  final image = await rec.endRecording().toImage(200, 400);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final data = bytes!.buffer.asUint8List();
  var total = 0.0;
  for (var i = 0; i < data.length; i += 4) {
    total += 0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2];
  }
  return total / (data.length / 4);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the storm paints a wash when nothing else provides the lightning',
      () async {
    final washed = await _meanLuminance(wash: true);
    final clean = await _meanLuminance(wash: false);
    expect(washed, lessThan(clean),
        reason: 'the drawn storm dims the screen when its wash is on');
  });

  test('with the wash off the screen stays light behind the art', () async {
    final clean = await _meanLuminance(wash: false);
    // The light backdrop is ~240; a full-strength wash drops it well below 200.
    expect(clean, greaterThan(200));
  });

  test('the pinned lightning asset is the one the pack ships', () {
    expect(PackWeather.assetFor(WxKind.storm),
        'assets/weather/pack/storm_lightning.webp');
    expect(PackWeather.allAssets, ['assets/weather/pack/storm_lightning.webp']);
  });
}
