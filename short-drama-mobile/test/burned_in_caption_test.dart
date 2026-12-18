// Burned-in dialogue (docs/BURNED-IN.md): 63 live series, 48 clean, 7 with a
// strip inside the caption band, 8 with one too high to clear.
//
// Three behaviours are guarded here, and the fourth guard is the one that
// matters most: a clean series must lay out exactly as it does today.
//
//   1. the model carries the field, and only the three measured codes;
//   2. a burned English strip does not open on the English track;
//   3. a flagged series raises the caption band clear of the strip;
//   4. a clean series keeps the 96 px band, unchanged.
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/presentation/drama/widgets/player/caption_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SeriesModel series(Map<String, dynamic> extra) => SeriesModel.fromJson({
      'id': 'series-x',
      'slug': 'x',
      'title': 'X',
      ...extra,
    });

void main() {
  tearDown(() => ZT.code = 'en');

  group('the field', () {
    test('is read from the payload', () {
      expect(series({'burnedInLanguage': 'tr'}).burnedInLanguage, 'tr');
      expect(series({'burnedInLanguage': 'en'}).burnedInLanguage, 'en');
      expect(series({'burnedInLanguage': 'ru'}).burnedInLanguage, 'ru');
    });

    test('is null when the payload has no flag', () {
      expect(series(const {}).burnedInLanguage, isNull);
      expect(series({'burnedInLanguage': null}).burnedInLanguage, isNull);
    });

    test('is null for a code this build has not measured', () {
      // A future code must not move the band to a place nobody has looked at.
      expect(series({'burnedInLanguage': 'de'}).burnedInLanguage, isNull);
      expect(series({'burnedInLanguage': ''}).burnedInLanguage, isNull);
      expect(series({'burnedInLanguage': 7}).burnedInLanguage, isNull);
    });

    test('is normalised, not trusted as typed', () {
      expect(series({'burnedInLanguage': ' TR '}).burnedInLanguage, 'tr');
    });
  });

  group('the track a burned-English series opens with', () {
    test('Arabic when the episode offers it, not English', () {
      ZT.code = 'en';
      expect(
          EpisodePlayerScreen.defaultCaptionLang(const ['ar', 'en'], null,
              burnedInLanguage: 'en'),
          'ar');
    });

    test('Chinese when there is no Arabic track', () {
      ZT.code = 'en';
      expect(
          EpisodePlayerScreen.defaultCaptionLang(const ['zh', 'en'], null,
              burnedInLanguage: 'en'),
          'zh');
    });

    test('off when English is the only track, rather than two English lines',
        () {
      ZT.code = 'en';
      expect(
          EpisodePlayerScreen.defaultCaptionLang(const ['en'], null,
              burnedInLanguage: 'en'),
          'off');
    });

    test('a saved preference still wins, English included', () {
      expect(
          EpisodePlayerScreen.defaultCaptionLang(const ['ar', 'en'], 'en',
              burnedInLanguage: 'en'),
          'en');
    });

    test('a burned Turkish strip does not change the track choice', () {
      ZT.code = 'zh';
      expect(
          EpisodePlayerScreen.defaultCaptionLang(const ['zh', 'en'], null,
              burnedInLanguage: 'tr'),
          'zh');
      ZT.code = 'en';
      expect(
          EpisodePlayerScreen.defaultCaptionLang(const ['zh', 'en'], null,
              burnedInLanguage: 'tr'),
          'en');
    });
  });

  group('the caption band', () {
    test('a clean series keeps 96 px, exactly', () {
      expect(
          EpisodePlayerScreen.captionBottomInset(
              burnedInLanguage: null, surface: const Size(1080, 1920)),
          96);
      expect(
          EpisodePlayerScreen.captionBottomInset(
              burnedInLanguage: null, surface: const Size(360, 480)),
          96);
    });

    test('a flagged series puts the cue bottom at 26% of the frame', () {
      // 1920 * 0.26 = 499.2, above the 140 floor. Compared with a tolerance
      // because 0.26 is not exact in binary: the product lands a hair above
      // 499.2 and an exact match here would be a test of floating point.
      const frame = Size(1080, 1920);
      for (final code in ['tr', 'ru', 'en']) {
        expect(
            EpisodePlayerScreen.captionBottomInset(
                burnedInLanguage: code, surface: frame),
            closeTo(499.2, 1e-9),
            reason: 'burned $code');
      }
    });

    test('the floor holds on a short screen', () {
      // 480 * 0.26 = 124.8, under the floor.
      expect(
          EpisodePlayerScreen.captionBottomInset(
              burnedInLanguage: 'tr', surface: const Size(360, 480)),
          closeTo(140, 1e-9));
    });

    test('a letterboxed landscape frame measures the frame, not the screen',
        () {
      // 360 / (16/9) = 202.5 tall frame; 26% of that is 52.65, under the floor.
      expect(
          EpisodePlayerScreen.captionBottomInset(
              burnedInLanguage: 'tr',
              surface: const Size(360, 800),
              aspectRatio: 16 / 9),
          140);
    });
  });

  group('the pill itself', () {
    const surface = Size(360, 800);

    Future<double> pillBottom(WidgetTester t, {double? bottomInset}) async {
      t.view.physicalSize = surface;
      t.view.devicePixelRatio = 1.0;
      await t.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: surface),
          child: Scaffold(
            body: Stack(children: [
              const Positioned.fill(child: ColoredBox(color: Colors.black)),
              Positioned.fill(
                  child: CaptionOverlay(
                      text: 'Burned in', fontSize: 18, bottomInset: bottomInset)),
            ]),
          ),
        ),
      ));
      await t.pump();
      final rect = t.getRect(find
          .ancestor(of: find.text('Burned in'), matching: find.byType(Container))
          .first);
      return surface.height - rect.bottom;
    }

    testWidgets('sits 96 px off the bottom when nothing is burned in',
        (t) async {
      expect(await pillBottom(t), 96);
    });

    testWidgets('moves up when the series is flagged', (t) async {
      expect(await pillBottom(t, bottomInset: 400), 400);
    });
  });
}
