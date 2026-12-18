import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/language_service.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The picker lists exactly the languages the interface speaks: English and
/// Chinese, both selectable, per the owner's order of 5 Dec (Arabic comes out,
/// English and Chinese stay). A device language or a value saved by an older
/// build that is not one of those two resolves to the English interface; it is
/// never offered in the picker again.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => SeriesModel.preferredLang = 'en');

  test('the picker lists English and Chinese, in order', () {
    expect(LanguageService.supportedLanguages.keys.toList(), [
      'en',
      'zh',
    ]);
    expect(LanguageService.languageFlags.keys.toSet(),
        LanguageService.supportedLanguages.keys.toSet());
    for (final code in LanguageService.supportedLanguages.keys) {
      expect(LanguageService.instance.getLanguageFlag(code), isNot('🌐'));
    }
  });

  test('Chinese and English translate the interface, everything else falls back', () {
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

  test('a language the app does not speak is refused, and nothing changes',
      () async {
    SharedPreferences.setMockInitialValues({});
    final provider = LocaleProvider();
    await Future<void>.delayed(Duration.zero);

    // The picker cannot offer es/ar/fr/hi/pt any more, so the provider refuses
    // them rather than storing a pick the UI has no row for.
    await expectLater(provider.setLocale('es'), throwsA(isA<Exception>()));

    expect(provider.preferredLanguage, 'en');
    expect(provider.locale?.languageCode, 'en');
    expect(SeriesModel.preferredLang, 'en');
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

    expect(provider.preferredLanguage, 'en');
    expect(provider.locale?.languageCode, 'en');
  });

  test('a saved Arabic preference loads the English interface', () async {
    // An install that picked Arabic while the picker still had it: the stored
    // value is no longer a language the app offers, so the interface comes up
    // in English and the pick is not resurrected.
    SharedPreferences.setMockInitialValues({'app_locale': 'ar'});
    final provider = LocaleProvider();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(provider.preferredLanguage, 'en');
    expect(provider.locale?.languageCode, 'en');
    expect(SeriesModel.preferredLang, 'en');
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

  test('a language saved by an older build resolves to English', () async {
    SharedPreferences.setMockInitialValues({'app_language': 'ar'});
    expect(await LanguageService.instance.getCurrentLanguage(), 'en');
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
