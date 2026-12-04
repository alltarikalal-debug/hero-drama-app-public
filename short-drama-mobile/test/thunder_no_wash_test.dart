import 'dart:ui' as ui;

import 'package:drama_now/services/media/weather_service.dart';
import 'package:drama_now/presentation/weather/widgets/pack_weather_layer.dart';
import 'package:drama_now/presentation/weather/widgets/weather_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  test('the pack ships exactly the five approved loops', () {
    expect(PackWeather.allAssets, [
      'assets/weather/pack/storm_lightning.webp',
      'assets/weather/pack/rain.webp',
      'assets/weather/pack/snow.webp',
      'assets/weather/pack/petals.webp',
      'assets/weather/pack/sparks.webp',
    ]);
  });

  test('assetFor resolves every loop kind and allAssets agrees with it', () {
    expect(PackWeather.assetFor(WxKind.storm),
        'assets/weather/pack/storm_lightning.webp');
    expect(PackWeather.assetFor(WxKind.rain), 'assets/weather/pack/rain.webp');
    expect(PackWeather.assetFor(WxKind.snow), 'assets/weather/pack/snow.webp');
    expect(PackWeather.assetFor(WxKind.petals),
        'assets/weather/pack/petals.webp');
    expect(PackWeather.assetFor(WxKind.sparks),
        'assets/weather/pack/sparks.webp');
    // Clouds are PackClouds' business; this overlay must never claim them.
    expect(PackWeather.assetFor(WxKind.clouds), isNull);
    for (final kind in WxKind.values) {
      final asset = PackWeather.assetFor(kind);
      if (asset != null) {
        expect(PackWeather.allAssets, contains(asset),
            reason: 'the loop for $kind is missing from allAssets, so the '
                'bundle checks below would never see it');
      }
    }
    expect(PackWeather.allAssets.toSet().length, PackWeather.allAssets.length,
        reason: 'allAssets must not list a loop twice');
  });

  // The no-wash rule is not just for the drawn storm: no bundled loop may
  // smuggle a wash in either. Every loop is particles and glow only, so
  // every frame of every asset must stay near-transparent — the worst real
  // frame (a lightning flash) averages 2.7% alpha with 0.6% near-opaque
  // pixels, while a painted tint sits an order of magnitude above both
  // lines. (Measured on the shipped files; thresholds keep honest margin
  // without letting a wash through.)
  test(
      'no bundled loop paints a wash: every frame of every asset stays '
      'near-transparent', () async {
    for (final asset in PackWeather.allAssets) {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      try {
        for (var f = 0; f < codec.frameCount; f++) {
          final frame = await codec.getNextFrame();
          final bytes =
              await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
          final px = bytes!.buffer.asUint8List();
          final n = px.length ~/ 4;
          var alphaSum = 0;
          var nearOpaque = 0;
          for (var i = 3; i < px.length; i += 4) {
            final a = px[i];
            alphaSum += a;
            if (a >= 250) nearOpaque++;
          }
          final meanAlpha = alphaSum / n / 255;
          expect(meanAlpha, lessThan(0.05),
              reason: '$asset frame $f averages '
                  '${(meanAlpha * 100).toStringAsFixed(1)}% alpha — that is '
                  'a wash, not particles');
          expect(nearOpaque / n, lessThan(0.02),
              reason: '$asset frame $f has '
                  '${(nearOpaque / n * 100).toStringAsFixed(1)}% near-opaque '
                  'pixels — a full-frame layer is hiding in the art');
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
