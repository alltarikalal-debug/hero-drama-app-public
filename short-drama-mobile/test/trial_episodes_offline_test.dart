// The offline trial set: three bundled episodes for each of three series.
//
// The site tells viewers the trial plays with no network, and the code says
// the APK carries the files and the offline bundle serves them. This pins the
// code path, not the claim: no device watched these, so this is evidence that
// the mapping resolves and the files are really in the bundle. A missing asset
// or a broken id now fails here instead of on a viewer's phone.
//
// What is asserted, per episode, through the real service the player uses:
//   * GET /episodes/<id>/playback answers from the bundle with no network;
//   * the URL is an `asset:` URL, never an http one;
//   * the file it names exists in the repo;
//   * pubspec declares the directory it lives in.
//
// Run it alone with:
//   flutter test test/trial_episodes_offline_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/api/api_client.dart';
import 'package:drama_now/services/drama/playback_service.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';

/// The three series the site names, and the episodes it promises.
const Map<String, List<String>> _trials = {
  'wolf-king-twins': [
    'assets/episodes/wolf-king-twins_ep01.mp4',
    'assets/episodes/wolf-king-twins_ep02.mp4',
    'assets/episodes/wolf-king-twins_ep03.mp4',
  ],
  'war-god': [
    'assets/episodes/war-god_ep01.mp4',
    'assets/episodes/war-god_ep02.mp4',
    'assets/episodes/war-god_ep03.mp4',
  ],
  'xiaofubao-fujia': [
    'assets/episodes/xiaofubao-fujia_ep01.mp4',
    'assets/episodes/xiaofubao-fujia_ep02.mp4',
    'assets/episodes/xiaofubao-fujia_ep03.mp4',
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ApiClient.instance.reset();
    // The offline bundle: the build that answers with no network at all, which
    // is the state the site's promise describes.
    RemoteConfigService.offlineBundleOverride = true;
  });

  tearDown(() {
    ApiClient.instance.reset();
    RemoteConfigService.offlineBundleOverride = null;
  });

  test('every promised trial episode plays from a bundled asset', () async {
    for (final entry in _trials.entries) {
      for (var i = 0; i < entry.value.length; i++) {
        final id = 'trial-${entry.key}-ep${i + 1}';
        final playback = await PlaybackService.instance.getPlayback(id);
        expect(playback, isNotNull, reason: '$id: no playback payload offline');
        final url = playback!.videoUrl ?? '';
        expect(url, 'asset:${entry.value[i]}',
            reason: '$id must play ${entry.value[i]} from the bundle, not $url');
        expect(url.startsWith('asset:'), isTrue,
            reason: '$id resolved to a network URL ($url): that is the defect');
        expect(url.contains('mock/sample.mp4'), isFalse,
            reason: '$id fell back to the sample clip instead of its own file');
      }
    }
  });

  test('every file those episodes name is really in the bundle', () {
    for (final files in _trials.values) {
      for (final f in files) {
        final file = File(f);
        expect(file.existsSync(), isTrue, reason: '$f is missing from the repo');
        expect(file.lengthSync(), greaterThan(0), reason: '$f is empty');
      }
    }
  });

  test('pubspec ships the directory those files live in', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('assets/episodes/'), isTrue,
        reason: 'the files are in the repo but not in the bundle: a viewer '
            'with no network would get nothing');
  });
}
