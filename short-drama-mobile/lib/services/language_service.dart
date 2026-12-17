import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' as ui;

/// Language service for managing app language
class LanguageService {
  static final LanguageService _instance = LanguageService._internal();
  static LanguageService get instance => _instance;

  LanguageService._internal();

  static const String _languageKey = 'app_language';
  static const String _subtitleKey = 'preferred_subtitle_language';
  static const String _defaultLanguage = 'en';

  /// The languages the picker offers, which are exactly the languages the
  /// interface is translated into: English and Chinese. The owner's order of
  /// 5 Dec is that Arabic comes out and those two stay, both selectable.
  ///
  /// The picker used to list seven languages, five of which could not change
  /// the interface - picking Español kept the UI in English and only stored a
  /// subtitle/dub preference that nothing read. A picker that offers a
  /// language the app does not speak reads as a broken app, so the list is now
  /// the truth: add a language here only when its ARB file is complete.
  static const Map<String, String> supportedLanguages = {
    'en': 'English',
    'zh': '中文',
  };

  /// Languages that actually translate the interface text. Equal to
  /// [supportedLanguages] today; kept separate so a subtitle-only language can
  /// be offered again without silently changing the interface.
  static const Set<String> interfaceLanguages = {'en', 'zh'};

  /// The name of each language as it is written in the interface itself, so a
  /// sentence about the offered languages is built from the same list the
  /// picker draws its rows from instead of naming them in prose. Arabic used to
  /// be named in that sentence while the picker no longer offered it.
  static const Map<String, Map<String, String>> languageNames = {
    'en': {'en': 'English', 'zh': '中文'},
    'zh': {'en': '英文', 'zh': '中文'},
  };

  /// Display name for [code] as the interface language [uiLanguage] writes it.
  String nameFor(String code, String uiLanguage) =>
      languageNames[uiLanguage]?[code] ?? supportedLanguages[code] ?? code;

  /// The interface languages in the order the picker lists them.
  List<String> get offeredInterfaceLanguages => [
        for (final code in supportedLanguages.keys)
          if (interfaceLanguages.contains(code)) code,
      ];

  /// Interface language for a picked language: the language itself when the
  /// interface is translated into it, English for everything else.
  static String interfaceLanguageFor(String code) =>
      interfaceLanguages.contains(code) ? code : 'en';

  /// True when the picked language is a subtitle/dub preference only.
  static bool isSubtitleOnly(String code) => !interfaceLanguages.contains(code);

  /// Flag emoji for each language.
  static const Map<String, String> languageFlags = {
    'en': '🇺🇸',
    'zh': '🇨🇳',
  };

  /// Preferred subtitle/dub language: whatever the user picked, Chinese and
  /// English included. Falls back to English.
  Future<String> getPreferredSubtitleLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_subtitleKey);
      if (saved != null && supportedLanguages.containsKey(saved)) return saved;
      return _defaultLanguage;
    } catch (_) {
      return _defaultLanguage;
    }
  }

  /// Remember the picked language as the subtitle/dub preference.
  Future<void> setPreferredSubtitleLanguage(String code) async {
    if (!supportedLanguages.containsKey(code)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_subtitleKey, code);
    } catch (_) {/* preference only */}
  }

  /// Get flag emoji for a language code.
  String getLanguageFlag(String languageCode) {
    return languageFlags[languageCode] ?? '🌐';
  }

  /// Get current language code
  Future<String> getCurrentLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLanguage = prefs.getString(_languageKey);

      if (savedLanguage != null &&
          supportedLanguages.containsKey(savedLanguage)) {
        return savedLanguage;
      }

      // Try to detect device language
      final deviceLanguage = _getDeviceLanguage();
      if (deviceLanguage != null &&
          supportedLanguages.containsKey(deviceLanguage)) {
        return deviceLanguage;
      }

      // Return default
      return _defaultLanguage;
    } catch (e) {
      debugPrint('❌ Error getting current language: $e');
      return _defaultLanguage;
    }
  }

  /// Set app language
  /// Note: This method is kept for backward compatibility
  /// The actual locale change should be done through LocaleProvider
  Future<void> setLanguage(String languageCode) async {
    try {
      if (!supportedLanguages.containsKey(languageCode)) {
        throw Exception('Unsupported language: $languageCode');
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_languageKey, languageCode);
      debugPrint('✅ Language preference saved: $languageCode');
    } catch (e) {
      debugPrint('❌ Error setting language: $e');
      rethrow;
    }
  }

  /// Get device language code
  String? _getDeviceLanguage() {
    try {
      final locale = ui.PlatformDispatcher.instance.locale;
      final languageCode = locale.languageCode;
      return languageCode;
    } catch (e) {
      debugPrint('❌ Error getting device language: $e');
      return null;
    }
  }

  /// Get language display name
  String getLanguageName(String languageCode) {
    return supportedLanguages[languageCode] ?? languageCode.toUpperCase();
  }

  /// Get all supported languages
  Map<String, String> getSupportedLanguages() {
    return supportedLanguages;
  }
}
