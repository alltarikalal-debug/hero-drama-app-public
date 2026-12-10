import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' as ui;
import '../../services/language_service.dart';
import 'package:drama_now/models/drama/series_model.dart';

/// Provider for managing app locale
class LocaleProvider extends ChangeNotifier {
  static const String _localeKey = 'app_locale';
  Locale? _locale;

  /// The language the user picked. It can be any of the languages the picker
  /// offers; English and Chinese change the interface, everything else
  /// (Arabic included) falls back to English text and is kept as the
  /// subtitle/dub preference.
  String _preferredLanguage = 'en';
  String get preferredLanguage => _preferredLanguage;

  LocaleProvider() {
    _loadLocale();
  }

  Locale? get locale => _locale;

  /// The interface locale for a device language code: the language itself when
  /// the interface is translated into it, English for everything else. Arabic
  /// is a subtitle/dub language now, so an Arabic device gets the English
  /// interface instead of asking for a locale the app does not support.
  static Locale localeForDeviceLanguage(String languageCode) =>
      LanguageService.supportedLanguages.containsKey(languageCode)
          ? Locale(LanguageService.interfaceLanguageFor(languageCode))
          : const Locale('en');

  @override
  void notifyListeners() {
    SeriesModel.preferredLang = _locale?.languageCode ?? 'en';
    super.notifyListeners();
  }

  /// Load saved locale or use device locale
  Future<void> _loadLocale() async {
    try {
      // QA emulator builds only: `--dart-define=QA_LOCALE=zh` boots the app in
      // that language, because the emulator's own locale cannot be changed
      // from adb without root. False in every build that is not QA_CAPTURE.
      const qaLocale = String.fromEnvironment('QA_LOCALE');
      if (const bool.fromEnvironment('QA_CAPTURE') &&
          qaLocale.isNotEmpty &&
          LanguageService.supportedLanguages.containsKey(qaLocale)) {
        _preferredLanguage = qaLocale;
        _locale = Locale(LanguageService.interfaceLanguageFor(qaLocale));
        notifyListeners();
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      final savedLocaleCode = prefs.getString(_localeKey);

      // A language saved by an older build may no longer be an interface
      // language. Anything that is not English or Chinese - Arabic, saved by
      // a build that still translated the UI, included - falls through to the
      // device check and then to English.
      if (savedLocaleCode != null &&
          LanguageService.supportedLanguages.containsKey(savedLocaleCode)) {
        _preferredLanguage = savedLocaleCode;
        _locale = Locale(LanguageService.interfaceLanguageFor(savedLocaleCode));
        notifyListeners();
        return;
      }

      // Try to detect device language
      final deviceLocale = ui.PlatformDispatcher.instance.locale;
      final languageCode = deviceLocale.languageCode;

      // Check if device language is supported
      if (LanguageService.supportedLanguages.containsKey(languageCode)) {
        _preferredLanguage = languageCode;
        _locale = localeForDeviceLanguage(languageCode);
        notifyListeners();
        return;
      }

      // Default to English
      _locale = const Locale('en');
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error loading locale: $e');
      _locale = const Locale('en');
      notifyListeners();
    }
  }

  /// Set app locale by language code
  Future<void> setLocale(String languageCode) async {
    try {
      if (!LanguageService.supportedLanguages.containsKey(languageCode)) {
        throw Exception('Unsupported locale: $languageCode');
      }

      _preferredLanguage = languageCode;
      _locale = Locale(LanguageService.interfaceLanguageFor(languageCode));
      notifyListeners();

      // Save the picked language and the interface locale it maps to.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_localeKey, languageCode);

      // Also update LanguageService for consistency, and remember the pick as
      // the subtitle/dub preference (Chinese and English included).
      await LanguageService.instance.setLanguage(languageCode);
      await LanguageService.instance
          .setPreferredSubtitleLanguage(languageCode);

      debugPrint('✅ Locale set to: $languageCode');
    } catch (e) {
      debugPrint('❌ Error setting locale: $e');
      rethrow;
    }
  }

  /// Clear saved locale and use device default
  Future<void> clearLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_localeKey);

      final deviceLocale = ui.PlatformDispatcher.instance.locale;
      final languageCode = deviceLocale.languageCode;

      // Route through the interface mapping, so a device set to Arabic (or any
      // other subtitle-only language) asks for a locale the app really
      // supports instead of an untranslated one.
      _locale = localeForDeviceLanguage(languageCode);

      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error clearing locale: $e');
    }
  }
}
