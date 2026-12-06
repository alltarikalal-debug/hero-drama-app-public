// A caption language is offered only when there is a track behind it.
//
// The failure this guards against is silent: the sheet lists a language, the
// viewer picks it, nothing resolves, and the screen just keeps showing no
// captions. So the test asserts the property over every bundled trial episode -
// every offered language resolves to text - rather than checking a label.
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every offered language for every trial episode resolves to cues', () async {
    final api = MockApi.instance;
    await api.ensureLoaded();
    var checked = 0;
    for (final epId in kTrialEpisodeAssets.keys) {
      final offered = api.captionLangsFor(epId);
      expect(offered, isNotEmpty, reason: 'trial episode $epId offers no captions at all');
      for (final lang in offered) {
        final text = api.vttForEpisode(epId, lang);
        expect(text, isNotNull,
            reason: '$epId offers "$lang" but no track resolves for it');
        expect(text!.contains('-->'), isTrue,
            reason: '$epId "$lang" resolved to something that is not a WebVTT cue list');
        checked++;
      }
    }
    expect(checked, greaterThan(0));
  });

  test('zh is offered for every trial episode and resolves to Chinese cues', () async {
    final api = MockApi.instance;
    await api.ensureLoaded();
    for (final epId in kTrialEpisodeAssets.keys) {
      final offered = api.captionLangsFor(epId);
      expect(offered.contains('zh'), isTrue,
          reason: '$epId has a bundled zh track but the mock does not offer it');
      final text = api.vttForEpisode(epId, 'zh');
      expect(text, isNotNull, reason: '$epId offers zh but no zh track resolves');
      // A Chinese cue, not a copied English one: the file must carry CJK.
      expect(RegExp(r'[\u4e00-\u9fff]').hasMatch(text!), isTrue,
          reason: '$epId zh track resolved to something with no Chinese in it');
    }
  });

  test('a language with no bundled track is not offered', () async {
    final api = MockApi.instance;
    await api.ensureLoaded();
    final epId = kTrialEpisodeAssets.keys.first;
    final offered = api.captionLangsFor(epId);
    // Nothing in this tree ships an es track; if one is added, the mock will
    // offer it and this assertion is the one that changes with the asset.
    expect(offered.contains('es'), isFalse,
        reason: 'es was offered for $epId but no es track is bundled');
    expect(api.vttForEpisode(epId, 'es'), isNull,
        reason: 'an es request resolved, so an es track exists after all');
  });
}
