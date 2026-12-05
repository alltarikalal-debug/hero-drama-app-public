import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/language_service.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The picker lists the seven main languages. Chinese and English translate
/// the interface; every other pick, Arabic included, keeps the interface in
/// English (the documented fallback) and is remembered as the subtitle/dub
/// language. Arabic translated the interface until INST-15 removed it on the
/// owner's instruction - the pick itself still works for subtitles and dubs.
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

  test('Chinese and English translate the interface, Arabic does not', () {
    expect(LanguageService.interfaceLanguages, {'en', 'zh'});
    expect(LanguageService.interfaceLanguageFor('zh'), 'zh');
    expect(LanguageService.interfaceLanguageFor('en'), 'en');
    // INST-15: the Arabic interface is gone, so an Arabic pick is a subtitle
    // and dub preference that leaves the interface in English.
    expect(LanguageService.interfaceLanguageFor('ar'), 'en');
    for (final other in const ['ar', 'es', 'fr', 'hi', 'pt']) {
      expect(LanguageService.interfaceLanguageFor(other), 'en',
          reason: '$other must fall back to the English interface');
      expect(LanguageService.isSubtitleOnly(other), isTrue);
    }
    expect(LanguageService.isSubtitleOnly('en'), isFalse);
    expect(LanguageService.isSubtitleOnly('zh'), isFalse);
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

  test('a saved Arabic preference loads the English interface, keeping Arabic',
      () async {
    // An install that picked Arabic while the UI still had it: the saved value
    // stays, the interface comes up in English, and Arabic remains the
    // subtitle/dub pick. No stored value has to be rewritten.
    SharedPreferences.setMockInitialValues({'app_locale': 'ar'});
    final provider = LocaleProvider();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(provider.preferredLanguage, 'ar');
    expect(provider.locale?.languageCode, 'en');
    expect(SeriesModel.preferredLang, 'en');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_locale'), 'ar',
        reason: 'the subtitle preference is not destroyed by the UI change');
  });

  test('a device language resolves to a locale the app supports', () {
    // The device path in _loadLocale and clearLocale both go through this, so
    // an Arabic device gets the English interface instead of asking for a
    // locale the app no longer ships.
    expect(LocaleProvider.localeForDeviceLanguage('ar'), const Locale('en'));
    expect(LocaleProvider.localeForDeviceLanguage('es'), const Locale('en'));
    expect(LocaleProvider.localeForDeviceLanguage('hi'), const Locale('en'));
    expect(LocaleProvider.localeForDeviceLanguage('zh'), const Locale('zh'));
    expect(LocaleProvider.localeForDeviceLanguage('en'), const Locale('en'));
    expect(LocaleProvider.localeForDeviceLanguage('xx'), const Locale('en'));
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
