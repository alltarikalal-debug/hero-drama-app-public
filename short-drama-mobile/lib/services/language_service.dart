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

  /// Interface languages. The app UI is English or Chinese: each of the two
  /// has a complete localization. Every other pick or device language falls
  /// back to English for the interface.
  /// The language picker lists the seven main languages, the way any app
  /// does. Only English and Chinese translate the interface itself: picking
  /// any other language keeps the interface in English (the documented
  /// fallback) and is remembered as the preferred subtitle/dub language.
  /// Arabic is one of those subtitle/dub picks: its interface translation was
  /// removed on the owner's instruction, so it no longer changes the UI.
  /// Add a language here and it shows up in the picker; add it to
  /// [interfaceLanguages] as well only when the interface is really
  /// translated into it.
  static const Map<String, String> supportedLanguages = {
    'en': 'English',
    'zh': '中文',
    'es': 'Español',
    'ar': 'العربية',
    'fr': 'Français',
    'hi': 'हिन्दी',
    'pt': 'Português',
  };

  /// Languages that actually translate the interface text.
  static const Set<String> interfaceLanguages = {'en', 'zh'};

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
    'es': '🇪🇸',
    'ar': '🇸🇦',
    'fr': '🇫🇷',
    'hi': '🇮🇳',
    'pt': '🇧🇷',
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
