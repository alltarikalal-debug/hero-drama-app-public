import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/language_service.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The picker lists the seven main languages. Chinese, English and Arabic
/// translate the interface (Arabic added by the F4 localization fix); every
/// other pick keeps the current interface text (the documented fallback)
/// and is remembered as the subtitle/dub language.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => SeriesModel.preferredLang = 'en');

  test('the picker lists the seven main languages, in order', () {
    expect(LanguageService.supportedLanguages.keys.toList(), [
      'en',
      'zh',
      'es',
      'ar',
      'fr',
      'hi',
      'pt',
    ]);
    expect(LanguageService.languageFlags.keys.toSet(),
        LanguageService.supportedLanguages.keys.toSet());
    for (final code in LanguageService.supportedLanguages.keys) {
      expect(LanguageService.instance.getLanguageFlag(code), isNot('🌐'));
    }
  });

  test('Chinese, English and Arabic translate the interface', () {
    expect(LanguageService.interfaceLanguages, {'en', 'zh', 'ar'});
    expect(LanguageService.interfaceLanguageFor('zh'), 'zh');
    expect(LanguageService.interfaceLanguageFor('en'), 'en');
    expect(LanguageService.interfaceLanguageFor('ar'), 'ar');
    for (final other in const ['es', 'fr', 'hi', 'pt']) {
      expect(LanguageService.interfaceLanguageFor(other), 'en',
          reason: '$other must fall back to the English interface');
      expect(LanguageService.isSubtitleOnly(other), isTrue);
    }
    expect(LanguageService.isSubtitleOnly('en'), isFalse);
    expect(LanguageService.isSubtitleOnly('zh'), isFalse);
    expect(LanguageService.isSubtitleOnly('ar'), isFalse);
  });

  test('a Spanish pick keeps English text and is saved for subtitles',
      () async {
    SharedPreferences.setMockInitialValues({});
    final provider = LocaleProvider();
    await Future<void>.delayed(Duration.zero);

    await provider.setLocale('es');

    expect(provider.preferredLanguage, 'es');
    expect(provider.locale?.languageCode, 'en');
    expect(SeriesModel.preferredLang, 'en');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_locale'), 'es');
    expect(await LanguageService.instance.getPreferredSubtitleLanguage(), 'es');
  });

  test('a Chinese pick changes the interface and the subtitle preference',
      () async {
    SharedPreferences.setMockInitialValues({});
    final provider = LocaleProvider();
    await Future<void>.delayed(Duration.zero);

    await provider.setLocale('zh');

    expect(provider.preferredLanguage, 'zh');
    expect(provider.locale?.languageCode, 'zh');
    expect(SeriesModel.preferredLang, 'zh');
    expect(await LanguageService.instance.getPreferredSubtitleLanguage(), 'zh');
  });

  test('a saved non-interface language loads as English text', () async {
    SharedPreferences.setMockInitialValues({'app_locale': 'es'});
    final provider = LocaleProvider();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(provider.preferredLanguage, 'es');
    expect(provider.locale?.languageCode, 'en');
  });

  test('a saved Arabic preference loads as the Arabic interface', () async {
    SharedPreferences.setMockInitialValues({'app_locale': 'ar'});
    final provider = LocaleProvider();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(provider.preferredLanguage, 'ar');
    expect(provider.locale?.languageCode, 'ar');
  });

  test('a language saved by an older build still resolves', () async {
    SharedPreferences.setMockInitialValues({'app_language': 'ar'});
    expect(await LanguageService.instance.getCurrentLanguage(), 'ar');
    expect(await LanguageService.instance.getPreferredSubtitleLanguage(), 'en');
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
    // A subtitle-only pick leaves the title text in English.
    for (final code in const ['es', 'ar', 'fr', 'hi', 'pt']) {
      SeriesModel.preferredLang = LanguageService.interfaceLanguageFor(code);
      expect(SeriesModel.fromJson(json).title, 'Peace, Year After Year');
    }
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
