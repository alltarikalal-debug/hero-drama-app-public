// The /config `features` block is keyed in camelCase now, and the paywall
// frequency cap moved out of it to the root of the body.
//
// The app reads those keys as bare strings, so a rename on the server lands as
// a flag that quietly stops matching: `feature('binge_mode')` returns the
// default (ON) for every value the server sends, and nothing fails. This file
// is the invariant that catches it - every `feature(...)` literal in lib/ must
// be camelCase, and the mock config the offline build reads must agree.
//
// Run it alone with:
//   flutter test test/config_feature_keys_test.dart

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/app_config_service.dart';

/// `feature('key')` or `feature("key")`, wherever it appears in lib/.
final RegExp _featureCall = RegExp('''feature\\(\\s*['"]([^'"]+)['"]''');

/// camelCase with no underscores: the shape the API's feature keys have.
final RegExp _camel = RegExp(r'^[a-z][a-zA-Z0-9]*$');

Iterable<File> _dartFiles(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

Map<String, List<String>> _featureKeys() {
  final found = <String, List<String>>{};
  for (final f in _dartFiles('lib')) {
    for (final m in _featureCall.allMatches(f.readAsStringSync())) {
      found.putIfAbsent(m.group(1)!, () => []).add(f.path);
    }
  }
  return found;
}

void main() {
  test('every features key the app asks for is camelCase', () {
    final keys = _featureKeys();

    // The control: a scan that found nothing would pass the loop below and
    // prove nothing. These three are read on the player and the shorts feed.
    for (final known in const ['shorts', 'captions', 'speedMenu']) {
      expect(keys.keys, contains(known),
          reason: 'the scan must see $known, or it is not reading lib/');
    }
    expect(keys.length, greaterThan(10));

    final snake = <String>[];
    keys.forEach((key, where) {
      if (!_camel.hasMatch(key)) snake.add('$key  (${where.first})');
    });
    expect(snake, isEmpty,
        reason: 'these keys carry a shape the API does not use:\n'
            '${snake.join('\n')}');
  });

  test('the paywall cap is read from the root, not from features', () {
    final cfg = AppConfigService.instance;
    cfg.applyPaywallDailyCapForTest(false);
    expect(cfg.paywallDailyCap, isFalse);
    cfg.applyPaywallDailyCapForTest(true);
    expect(cfg.paywallDailyCap, isTrue);
    expect(_featureKeys().keys, isNot(contains('paywallDailyCap')),
        reason: 'the cap is no longer a features flag');
  });

  test('the mock config matches the API shape', () {
    final raw = File('assets/mock/config.json').readAsStringSync();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final features = (json['features'] as Map).cast<String, dynamic>();

    expect(features, isNotEmpty);
    for (final key in features.keys) {
      expect(_camel.hasMatch(key), isTrue,
          reason: 'assets/mock/config.json features.$key is not camelCase');
    }
    expect(features.containsKey('paywall_daily_cap'), isFalse,
        reason: 'the cap moved to the root of the body');
    expect(json['paywallDailyCap'], isA<bool>(),
        reason: 'the offline build needs the root key the API now sends');
    // Spot-check a rename that is easy to half-do: the flag and the tutorial
    // copy are the same word.
    expect(features['swipeNextEpisode'], isTrue);
  });
}
