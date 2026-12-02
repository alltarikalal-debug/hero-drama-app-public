import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/language_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The interface is Chinese or English, nothing else. Arabic is a subtitle and
/// dub language inside the player; it must never be an interface language.
void main() {
  tearDown(() => SeriesModel.preferredLang = 'en');

  test('the interface offers exactly English and Chinese', () {
    expect(LanguageService.supportedLanguages.keys.toSet(), {'en', 'zh'});
    expect(LanguageService.languageFlags.keys.toSet(), {'en', 'zh'});
  });

  test('Arabic is not an interface language any more', () {
    expect(LanguageService.supportedLanguages.containsKey('ar'), isFalse);
    expect(LanguageService.languageFlags.containsKey('ar'), isFalse);
    for (final legacy in const ['ar', 'es', 'fr', 'de', 'ja', 'ko', 'tr']) {
      expect(LanguageService.supportedLanguages.containsKey(legacy), isFalse,
          reason: '$legacy must not be offered as an interface language');
    }
  });

  test('a Chinese UI shows the Chinese title, everything else English', () {
    final json = {
      'id': 'series-test',
      'title': '岁岁安安，人间清欢',
      'titleZh': '岁岁安安，人间清欢',
      'titleEn': 'Peace, Year After Year',
      'titleAr': 'سنة بعد سنة',
    };
    SeriesModel.preferredLang = 'zh';
    expect(SeriesModel.fromJson(json).title, '岁岁安安，人间清欢');
    SeriesModel.preferredLang = 'en';
    expect(SeriesModel.fromJson(json).title, 'Peace, Year After Year');
    // A language left over from an older build still lands on English.
    SeriesModel.preferredLang = 'ar';
    expect(SeriesModel.fromJson(json).title, 'Peace, Year After Year');
    // No Chinese title in the data: the Chinese UI falls back to English.
    SeriesModel.preferredLang = 'zh';
    expect(
      SeriesModel.fromJson(
        {'id': 'series-test', 'title': '原题', 'titleEn': 'English title'},
      ).title,
      'English title',
    );
  });
}
