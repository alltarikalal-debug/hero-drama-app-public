// Player sweep question: choosing 中文 or English in the caption sheet looked
// like it changed nothing. The player's only render source is _captionCues,
// refilled by _applyCaptionLang from fetchCaptionVtt(episodeId, lang), so the
// switch is real only if each language returns its own track. This pins that
// half of the path for the bundled episodes, including the new Arabic tracks.
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/drama/playback_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async => MockApi.instance.ensureLoaded());

  test('every offered language fetches its own track, never the same text',
      () async {
    const ep = 'trial-wolf-king-twins-ep1';
    final langs = MockApi.instance.captionLangsFor(ep);
    expect(langs.length, greaterThanOrEqualTo(2),
        reason: 'a caption sheet with one language cannot be switched');
    final byLang = <String, String>{};
    for (final lang in langs) {
      final vtt = await PlaybackService.instance.fetchCaptionVtt(ep, lang);
      expect(vtt, isNotNull, reason: 'offered $lang but no track behind it');
      byLang[lang] = vtt!;
    }
    for (final a in langs) {
      for (final b in langs) {
        if (a == b) continue;
        expect(byLang[a], isNot(byLang[b]),
            reason: '$a and $b return the same track, so switching shows nothing new');
      }
    }
  });

  test('the Arabic tracks the build ships are offered and served', () async {
    const ep = 'trial-wolf-king-twins-ep1';
    expect(MockApi.instance.captionLangsFor(ep), contains('ar'));
    final ar = await PlaybackService.instance.fetchCaptionVtt(ep, 'ar');
    expect(ar, isNotNull);
    expect(ar, contains('-->'), reason: 'a real WebVTT cue, not a stub');
  });
}
