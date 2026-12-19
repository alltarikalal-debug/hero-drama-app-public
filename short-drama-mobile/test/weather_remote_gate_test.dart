// The weather layer's dashboard switch never worked.
//
// It read `features.weather_events`, a key the API has never sent, and
// feature() answers true for a key that is missing - so the switch was a
// decoration. It now reads `features.weatherEvents`, which the API sends, and
// the second half (`experience.weatherEnabled`) is gone with the field.
//
// Proven by the third case: the old key, present and false, must not turn the
// layer off, because nothing reads it any more.

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/weather/widgets/weather_layer.dart';
import 'package:drama_now/services/app_config_service.dart';

void main() {
  final cfg = AppConfigService.instance;

  tearDown(() => cfg.applyFeaturesForTest(const {}));

  test('the dashboard switch turns the layer off', () {
    cfg.applyFeaturesForTest(const {'weatherEvents': false});
    expect(weatherLayerEnabled(), isFalse);
  });

  test('and on again', () {
    cfg.applyFeaturesForTest(const {'weatherEvents': true});
    expect(weatherLayerEnabled(), isTrue);
  });

  test('a config that does not carry the key leaves the layer on', () {
    cfg.applyFeaturesForTest(const {});
    expect(weatherLayerEnabled(), isTrue,
        reason: 'the layer was on before the switch existed; a config that '
            'has not loaded must not change that');
  });

  test('the old key gates nothing', () {
    cfg.applyFeaturesForTest(const {'weather_events': false});
    expect(weatherLayerEnabled(), isTrue,
        reason: 'weather_events was never sent by the API and is not read');
  });
}
