// The caption button has to offer every language the episode really carries,
// Arabic included, and an Arabic cue has to be set right-to-left in the
// bundled Naskh face. Both are checked here against the files the build ships.

import 'package:drama_now/presentation/drama/widgets/player/caption_overlay.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  test('a bundled episode offers English, Chinese and Arabic', () {
    final langs = MockApi.instance.captionLangsFor('trial-war-god-ep2');
    expect(langs, containsAll(<String>['ar', 'en', 'zh']),
        reason: 'the episode ships all three tracks, so all three are offered');
  });

  test('every bundled episode with en and zh also carries ar', () {
    // Same episode set in all three languages: a viewer never sees a language
    // offered for one episode of a series and missing from the next.
    for (final ep in const [
      'trial-cthulhu-abyss-ep1',
      'trial-war-god-ep1',
      'trial-war-god-ep2',
      'trial-war-god-ep3',
      'trial-wolf-king-twins-ep1',
      'trial-wolf-king-twins-ep2',
      'trial-wolf-king-twins-ep3',
      'trial-xiaofubao-fujia-ep1',
      'trial-xiaofubao-fujia-ep2',
      'trial-xiaofubao-fujia-ep3',
    ]) {
      expect(MockApi.instance.captionLangsFor(ep), containsAll(<String>['ar', 'en', 'zh']),
          reason: '$ep is missing a track');
    }
  });

  test('the Arabic track parses into cues', () {
    final vtt = MockApi.instance.vttForEpisode('trial-war-god-ep2', 'ar');
    expect(vtt, isNotNull);
    final cues = parseWebVtt(vtt!);
    expect(cues, isNotEmpty);
    expect(cues.every((c) => c.text.trim().isNotEmpty), isTrue);
    // The file is Arabic, not the English track under another name.
    expect(cues.any((c) => isArabicScript(c.text)), isTrue);
  });

  testWidgets('an Arabic cue is drawn right-to-left in the Naskh face',
      (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: CaptionOverlay(text: 'لا مكان لك للهرب.', fontSize: 16),
      ),
    ));
    await t.pump();
    final text = t.widget<Text>(find.text('لا مكان لك للهرب.'));
    expect(text.textDirection, TextDirection.rtl);
    expect(text.style?.fontFamily, 'NotoNaskhArabic');
  });

  testWidgets('a Chinese cue stays left-to-right in the app face', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: CaptionOverlay(text: '你好，世界。', fontSize: 16),
      ),
    ));
    await t.pump();
    final text = t.widget<Text>(find.text('你好，世界。'));
    expect(text.textDirection, TextDirection.ltr);
    expect(text.style?.fontFamily, isNot('NotoNaskhArabic'));
  });
}
