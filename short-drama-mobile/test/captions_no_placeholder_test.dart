// No episode shows demo text in place of its own captions.
//
// The app used to serve one shared file, assets/mock/sub_en.vtt, as the track
// for every episode that had no file of its own. Its first cue reads "Demo
// subtitles: this is where the series subtitles appear", and the audit saw it
// on a 412 English player. The file is gone and there is no app-wide fallback:
// an episode either has its own uploaded track or offers no languages at all.
// In production the missing ones arrive through the dashboard upload path.
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the demo track is no longer bundled', () async {
    await expectLater(
      rootBundle.loadString('assets/mock/sub_en.vtt'),
      throwsA(isA<FlutterError>()),
      reason: 'assets/mock/sub_en.vtt still ships, so some episode can still '
          'resolve to demo text',
    );
  });

  test('an episode with no uploaded track offers no caption languages', () async {
    final api = MockApi.instance;
    await api.ensureLoaded();
    // A catalogue episode: the mock has no file under assets/mock/subs for it.
    const epId = 'series-lib-1-ep1';
    expect(api.captionLangsFor(epId), isEmpty,
        reason: '$epId has no bundled track, so it must offer no languages');
    expect(api.vttForEpisode(epId, 'en'), isNull);
    expect(api.vttForEpisode(epId, 'zh'), isNull);
  });

  test('every bundled track belongs to the episode it is named for', () async {
    final api = MockApi.instance;
    await api.ensureLoaded();
    for (final epId in kTrialEpisodeAssets.keys) {
      final offered = api.captionLangsFor(epId);
      for (final lang in offered) {
        final text = api.vttForEpisode(epId, lang);
        expect(text, isNotNull);
        expect(text!.contains('Demo subtitles'), isFalse,
            reason: '$epId $lang resolves to demo text');
      }
    }
  });
}
