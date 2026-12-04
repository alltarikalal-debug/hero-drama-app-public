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
  /// offers; English, Chinese and Arabic change the interface, everything
  /// else falls back to English text and is kept as the subtitle/dub
  /// preference.
  String _preferredLanguage = 'en';
  String get preferredLanguage => _preferredLanguage;

  LocaleProvider() {
    _loadLocale();
  }

  Locale? get locale => _locale;

  @override
  void notifyListeners() {
    SeriesModel.preferredLang = _locale?.languageCode ?? 'en';
    super.notifyListeners();
  }

  /// Load saved locale or use device locale
  Future<void> _loadLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLocaleCode = prefs.getString(_localeKey);

      // A language saved by an older build may no longer be an interface
      // language. Anything that is not English, Chinese or Arabic falls
      // through to the device check and then to English.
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
        _locale = Locale(LanguageService.interfaceLanguageFor(languageCode));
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

      if (LanguageService.supportedLanguages.containsKey(languageCode)) {
        _locale = Locale(languageCode);
      } else {
        _locale = const Locale('en');
      }

      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error clearing locale: $e');
    }
  }
}
