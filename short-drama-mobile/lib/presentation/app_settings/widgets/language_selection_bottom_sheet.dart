import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../l10n/app_localizations.dart';
import '../../../services/language_service.dart';
import '../../../providers/app/locale_provider.dart';
// Styles in this sheet use AppType.bodyFamily directly instead of
// GoogleFonts.inter(): Inter is already a pubspec-declared family, and the
// google_fonts call would re-register the same files through FontLoader.
// That async registration makes the engine post a fontsChange message, and
// every attached RenderParagraph answers it with a one-shot transient frame
// callback — if the message lands after the tree's last frame (e.g. while
// this sheet is being dismissed), the callback is stranded and the scheduler
// reports "an animation is still running even after the widget tree was
// disposed".
import '../../../theme/typography.dart';
import '../../../widgets/top_toast.dart';

/// D4 hardening (V2 audit): never force-unwrap the localization lookup on
/// the settings path — fall back to English via the generated lookup when
/// the active locale lacks ARB coverage.
AppLocalizations _safeL10n(BuildContext context) =>
    AppLocalizations.of(context) ??
    lookupAppLocalizations(const Locale('en'));

/// The offered languages as one phrase: 英文和中文 / English and 中文.
String _joinLanguages(List<String> names, String uiLanguage) {
  if (names.isEmpty) return '';
  if (names.length == 1) return names.first;
  final zh = uiLanguage.startsWith('zh');
  final head = names.sublist(0, names.length - 1).join(zh ? '、' : ', ');
  return '$head${zh ? '和' : ' and '}${names.last}';
}


class LanguageSelectionBottomSheet extends StatelessWidget {
  final VoidCallback? onLocaleChanged;

  const LanguageSelectionBottomSheet({
    super.key,
    this.onLocaleChanged,
  });

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onLocaleChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppTheme.elevatedPanelBackground(isDark),
      shape: AppTheme.settingsSheetShape,
      builder: (sheetContext) => LanguageSelectionBottomSheet(
        onLocaleChanged: onLocaleChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _safeL10n(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? AppTheme.dividerDark : AppTheme.dividerLight;
    final primaryText =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final secondaryText =
        isDark ? AppTheme.textSecondaryDark : AppTheme.textSecondaryLight;
    final supportedLanguages = LanguageService.instance.getSupportedLanguages();
    // The hint names the interface languages, and it is built from the same
    // list the rows come from: a language added to or removed from
    // LanguageService changes the sentence with it.
    final uiLanguage = Localizations.localeOf(context).languageCode;
    final offeredNames = [
      for (final code in LanguageService.instance.offeredInterfaceLanguages)
        LanguageService.instance.nameFor(code, uiLanguage),
    ];

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: AppTheme.settingsSheetDecoration(
          isDark: isDark,
          secondaryTextColor: secondaryText,
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(5.w, 0, 5.w, 2.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(height: 1.2.h),
                Container(
                  width: 12.w,
                  height: 4,
                  decoration: BoxDecoration(
                    color: dividerColor.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  l10n.selectLanguage,
                  style: TextStyle(
                    fontFamily: AppType.bodyFamily,
                    fontFamilyFallback: AppType.fallback,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                ),
                SizedBox(height: 0.8.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 1.w),
                  child: Text(
                    l10n.languageSheetHint(
                        _joinLanguages(offeredNames, uiLanguage)),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppType.bodyFamily,
                      fontFamilyFallback: AppType.fallback,
                      fontSize: 12.5,
                      height: 1.35,
                      color: secondaryText,
                    ),
                  ),
                ),
                SizedBox(height: 1.6.h),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: supportedLanguages.length,
                    separatorBuilder: (_, __) => SizedBox(height: 0.8.h),
                    itemBuilder: (context, index) {
                      final languageCode =
                          supportedLanguages.keys.elementAt(index);
                      final languageName = supportedLanguages[languageCode]!;
                      final flag = LanguageService.instance
                          .getLanguageFlag(languageCode);

                      return Consumer<LocaleProvider>(
                        builder: (context, localeProvider, _) {
                          // Tick the language the user picked, not the
                          // interface locale it maps to.
                          final isSelected =
                              localeProvider.preferredLanguage == languageCode;

                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _selectLanguage(
                                context,
                                languageCode: languageCode,
                                languageName: languageName,
                              ),
                              child: Ink(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 4.w,
                                  vertical: 1.4.h,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: isSelected
                                      ? AppTheme.accentBlue.withValues(
                                          alpha: isDark ? 0.18 : 0.12,
                                        )
                                      : (isDark
                                          ? AppTheme.cardDarkBlue
                                              .withValues(alpha: 0.45)
                                          : AppTheme.surfaceLight),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppTheme.accentBlue
                                            .withValues(alpha: 0.45)
                                        : dividerColor.withValues(
                                            alpha: isDark ? 0.12 : 0.18,
                                          ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      flag,
                                      style: TextStyle(fontSize: 22.sp),
                                    ),
                                    SizedBox(width: 3.5.w),
                                    Expanded(
                                      child: Text(
                                        languageName,
                                        style: TextStyle(
                                          fontFamily: AppType.bodyFamily,
                                          fontFamilyFallback: AppType.fallback,
                                          fontSize: 15,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: primaryText,
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.check_circle_rounded,
                                        color: AppTheme.accentBlue,
                                        size: 20,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _selectLanguage(
    BuildContext context, {
    required String languageCode,
    required String languageName,
  }) async {
    final l10n = _safeL10n(context);
    try {
      final localeProvider =
          Provider.of<LocaleProvider>(context, listen: false);
      await localeProvider.setLocale(languageCode);
      if (!context.mounted) return;
      Navigator.pop(context);
      await Future.delayed(const Duration(milliseconds: 150));
      onLocaleChanged?.call();
      if (!context.mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        final updatedL10n = AppLocalizations.of(context);
        if (updatedL10n != null) {
          // Picking a language the interface is not translated into keeps the
          // text in English; say so instead of claiming the app changed.
          final message = LanguageService.isSubtitleOnly(languageCode)
              ? updatedL10n.subtitleOnlySaved(languageName)
              : updatedL10n.languageChanged(languageName);
          showTopToastInfo(
            context,
            message,
            duration: const Duration(seconds: 2),
          );
        }
      });
    } catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context);
      showTopToastError(context, l10n.failedToChangeLanguage(e.toString()));
    }
  }
}
