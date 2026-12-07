import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sizer/sizer.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_export.dart';
import '../../theme/typography.dart';
import '../../providers/app/user_provider.dart';
import 'package:drama_now/services/auth/auth_service.dart';
import '../../services/system/app_lock_service.dart';
import '../../services/content_protection_service.dart';
import '../../services/language_service.dart';
import '../../providers/app/locale_provider.dart';
import '../../core/app_version.dart';
import '../../services/luxury_settings_service.dart';
import '../../services/paywall_preload_service.dart';
import '../../services/revenuecat_service.dart';
import '../../services/rating_service.dart';
import '../../services/legal_url_launcher.dart';
import '../../services/drama/drama_service.dart';
import '../legal/legal_screens.dart';
import '../legal/legal_config.dart';
import '../../providers/app/theme_provider.dart';
import '../../services/onesignal_service.dart';
import '../../services/player_tutorial.dart';
import '../../services/account_service.dart';
import '../account/delete_account_dialog.dart';
import './widgets/email_auth_bottom_sheet.dart';
import './widgets/language_selection_bottom_sheet.dart';
import './widgets/settings_anon_account_row.dart';
import './widgets/settings_opacity_tap.dart';
import './widgets/notification_settings_bottom_sheet.dart';
import './widgets/sign_in_options_bottom_sheet.dart';
import './widgets/settings_menu_card.dart';
import './widgets/settings_promo_banner.dart';
import './widgets/settings_social_contact_card.dart';
import 'package:flutter/services.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/header_glass_chip.dart';
import '../../widgets/top_toast.dart';

/// D4 hardening (V2 visual audit): never force-unwrap the localization
/// lookup on the settings path. If the active locale ever lacks ARB
/// coverage, fall back to English through the generated lookup instead of
/// crashing the whole screen — the same philosophy as the onboarding
/// widgets' `?.` + English-fallback pattern, applied to the whole object.
AppLocalizations _settingsL10n(BuildContext context) =>
    AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));

class AppSettings extends StatefulWidget {
  final bool hideAppBar; // When true, hides AppBar for PageView usage

  const AppSettings({super.key, this.hideAppBar = false});

  @override
  State<AppSettings> createState() => _AppSettingsState();
}

class _AppSettingsState extends State<AppSettings>
    with TickerProviderStateMixin {
  final ValueNotifier<bool> _signInSheetGoogleBusy = ValueNotifier(false);
  final ValueNotifier<bool> _signInSheetAppleBusy = ValueNotifier(false);
  final ValueNotifier<bool> _deleteAccountBusy = ValueNotifier(false);
  late final AnimationController _settingsListEntranceController;

  @override
  void initState() {
    super.initState();
    _settingsListEntranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _settingsListEntranceController.forward();
    });
    _refreshAppLockState();
  }

  Future<void> _refreshAppLockState() async {
    final has = await AppLockService.instance.hasPin();
    if (mounted) setState(() => _appLockHasPin = has);
  }

  // Optimistic playback overrides (null = use the server profile value).
  bool? _autoplayOverride;

  /// Round 5: whether an app-lock PIN exists in secure storage
  /// (refreshed after every app-lock flow).
  bool _appLockHasPin = false;

  @override
  void dispose() {
    _signInSheetGoogleBusy.dispose();
    _signInSheetAppleBusy.dispose();
    _deleteAccountBusy.dispose();
    _settingsListEntranceController.dispose();
    super.dispose();
  }

  Future<void> _showSignInOptionsSheet() async {
    await SignInOptionsBottomSheet.show(
      context,
      googleLoadingListenable: _signInSheetGoogleBusy,
      appleLoadingListenable: _signInSheetAppleBusy,
      onGoogle: _handleGoogleSignIn,
      onApple: _handleAppleSignIn,
      onEmail: () {
        Navigator.of(context).pop();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final isDark = Theme.of(context).brightness == Brightness.dark;
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            backgroundColor: AppTheme.elevatedPanelBackground(isDark),
            shape: AppTheme.settingsSheetShape,
            builder: (context) => const EmailAuthBottomSheet(),
          );
        });
      },
    ).whenComplete(() {
      _signInSheetGoogleBusy.value = false;
      _signInSheetAppleBusy.value = false;
    });
  }

  /// 0→1 progress for the [index]th list row while [_settingsListEntranceController] runs.
  double _settingsListStaggerT(int index, double controllerValue) {
    const delay = 0.048;
    const span = 0.40;
    final start = index * delay;
    final end = (start + span).clamp(0.0, 1.0);
    if (controllerValue <= start) return 0;
    if (controllerValue >= end) return 1;
    return (controllerValue - start) / (end - start);
  }

  Widget _settingsListEntrance({
    required int index,
    required Widget child,
  }) {
    const slidePx = 14.0;
    return AnimatedBuilder(
      animation: _settingsListEntranceController,
      builder: (context, _) {
        final linear = _settingsListStaggerT(
          index,
          _settingsListEntranceController.value,
        );
        final t = Curves.easeOutCubic.transform(linear);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, slidePx * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Listen to locale changes to rebuild when language changes
    return Consumer<LocaleProvider>(
      builder: (context, localeProvider, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final bgColor =
            isDark ? AppTheme.backgroundDark : AppTheme.backgroundLight;

        final bodyContent = _buildBodyContent(context);

        // When used in PageView (hideAppBar=true), return just the body content
        // The Scaffold in MainTabs sets backgroundColor, so we don't need to wrap in Container
        // The Scaffold body automatically accounts for bottomNavigationBar height
        if (widget.hideAppBar) {
          return bodyContent;
        }

        return Scaffold(
          backgroundColor: bgColor,
          appBar: AppBar(
            backgroundColor: bgColor,
            elevation: 0,
            leadingWidth: 56,
            leading: Padding(
              padding: EdgeInsets.only(left: 4.w),
              child: Align(
                alignment: Alignment.centerLeft,
                child: HeaderGlassIconButton(
                  isDark: isDark,
                  icon: Icons.close_rounded,
                  onTap: () => Navigator.pop(context),
                ),
              ),
            ),
            title: Text(
              _settingsL10n(context).settings,
              style: AppType.body(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppTheme.textPrimaryDark
                    : AppTheme.textPrimaryLight,
              ),
            ),
            centerTitle: true,
          ),
          body: bodyContent,
        );
      },
    );
  }

  Widget _buildBodyContent(BuildContext context) {
    final l10n = _settingsL10n(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final secondaryTextColor =
        isDark ? AppTheme.textSecondaryDark : AppTheme.textSecondaryLight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final topSpacer = (constraints.maxHeight * 0.022).clamp(6.0, 18.0);
        final bottomPadding = MediaQuery.of(context).padding.bottom;
        final bottomNavBarHeight = (2.h * 2) + 24.0;

        return SingleChildScrollView(
          padding: EdgeInsets.only(bottom: bottomNavBarHeight + bottomPadding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Padding(
                padding: EdgeInsets.only(top: topSpacer),
                child: Column(
                  children: [
                    _settingsListEntrance(
                      index: 0,
                      child: SettingsPromoBanner(isDark: isDark),
                    ),
                    SizedBox(height: 2.h),
                    Consumer<UserProvider>(
                      builder: (context, userProvider, _) {
                        var listAnimIndex = 1;
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _settingsListEntrance(
                              index: listAnimIndex++,
                              child: SettingsMenuCard(
                                isDark: isDark,
                                secondaryTextColor: secondaryTextColor,
                                children: [
                                  _buildLanguageRow(
                                      isDark, textColor, secondaryTextColor),
                                  _buildSettingsRow(
                                    icon: isDark
                                        ? Icons.light_mode_outlined
                                        : Icons.dark_mode_outlined,
                                    title:
                                        isDark ? l10n.lightMode : l10n.darkMode,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: () => context
                                        .read<ThemeProvider>()
                                        .toggleTheme(),
                                  ),
                                  _buildSettingsRow(
                                    icon: OneSignalService.isEnabled
                                        ? Icons.notifications_active_outlined
                                        : Icons.notifications_off_outlined,
                                    title: l10n.notifications,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: () async {
                                      await NotificationSettingsBottomSheet
                                          .show(context);
                                      if (mounted) setState(() {});
                                    },
                                  ),
                                  _buildSettingsRow(
                                    icon: Icons.gesture_rounded,
                                    title: l10n.playerTutorialRow,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: () async {
                                      await PlayerTutorial.requestReplay();
                                      if (context.mounted) {
                                        showAppToastSuccess(
                                          context,
                                          l10n.playerTutorialReplayHint,
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 2.h),
                            _settingsListEntrance(
                              index: listAnimIndex++,
                              child: SettingsMenuCard(
                                isDark: isDark,
                                secondaryTextColor: secondaryTextColor,
                                children: [
                                  _buildSettingsSwitchRow(
                                    icon: Icons.play_circle_outline,
                                    title: l10n.settingsAutoplayNextEpisode,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    value: _autoplayOverride ??
                                        userProvider.user?.autoplayNext ??
                                        true,
                                    onChanged: _setAutoplay,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 2.h),
                            _settingsListEntrance(
                              index: listAnimIndex++,
                              child: SettingsMenuCard(
                                isDark: isDark,
                                secondaryTextColor: secondaryTextColor,
                                children: [
                                  ListenableBuilder(
                                    listenable: LuxurySettingsService.instance,
                                    builder: (context, _) {
                                      final luxury =
                                          LuxurySettingsService.instance;
                                      return Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _buildSettingsSwitchRow(
                                            icon: Icons
                                                .stay_current_portrait_rounded,
                                            title: l10n.settingsKeepScreenOn,
                                            textColor: textColor,
                                            secondaryTextColor:
                                                secondaryTextColor,
                                            value: luxury.keepScreenOn,
                                            onChanged: luxury.setKeepScreenOn,
                                          ),
                                          _buildSettingsSwitchRow(
                                            icon: Icons.vibration_rounded,
                                            title: l10n.settingsHapticFeedback,
                                            textColor: textColor,
                                            secondaryTextColor:
                                                secondaryTextColor,
                                            value: luxury.hapticsEnabled,
                                            onChanged: luxury.setHapticsEnabled,
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                  // Release builds lock protection to
                                  // whole-app, so there is no choice to
                                  // offer: a status row, no chevron, no tap
                                  // target, the notice printed under it.
                                  // (QA capture builds keep the picker.)
                                  if (LuxurySettingsService.protectionLocked)
                                    Container(
                                      key: const ValueKey(
                                          'content-protection-status'),
                                      padding: EdgeInsets.symmetric(
                                          horizontal: 4.w, vertical: 2.h),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _settingsRowLayout(
                                            icon: Icons.no_photography_outlined,
                                            title:
                                                l10n.settingsContentProtection,
                                            textColor: textColor,
                                            secondaryTextColor:
                                                secondaryTextColor,
                                            trailing: Text(
                                              _protectionLabel(
                                                  l10n,
                                                  LuxurySettingsService.instance
                                                      .protectionLevel),
                                              style: AppType.body(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                                color: secondaryTextColor,
                                              ),
                                            ),
                                          ),
                                          SizedBox(height: 0.8.h),
                                          Text(
                                            l10n.settingsProtectionLockedNotice,
                                            style: AppType.body(
                                              fontSize: 12,
                                              color: secondaryTextColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    _buildSettingsRow(
                                      icon: Icons.no_photography_outlined,
                                      title: l10n.settingsContentProtection,
                                      isDark: isDark,
                                      textColor: textColor,
                                      secondaryTextColor: secondaryTextColor,
                                      onTap: LuxurySettingsService
                                              .protectionLocked
                                          ? () => ScaffoldMessenger.of(context)
                                              .showSnackBar(SnackBar(
                                                  content: Text(l10n
                                                      .settingsProtectionLockedNotice)))
                                          : _showProtectionPicker,
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _protectionLabel(
                                                l10n,
                                                LuxurySettingsService
                                                    .instance.protectionLevel),
                                            style: AppType.body(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: secondaryTextColor,
                                            ),
                                          ),
                                          SizedBox(width: 1.w),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            color: secondaryTextColor,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    ),
                                  _buildSettingsRow(
                                    icon: Icons.lock_rounded,
                                    title: l10n.settingsAppLock,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: _showAppLockSheet,
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          LuxurySettingsService
                                                  .instance.appLockEnabled
                                              ? l10n.onLabel
                                              : l10n.offLabel,
                                          style: AppType.body(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: secondaryTextColor,
                                          ),
                                        ),
                                        SizedBox(width: 1.w),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          color: secondaryTextColor,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 2.h),
                            _settingsListEntrance(
                              index: listAnimIndex++,
                              child: SettingsMenuCard(
                                isDark: isDark,
                                secondaryTextColor: secondaryTextColor,
                                children: [
                                  _buildSettingsRow(
                                    icon: Icons.cleaning_services_outlined,
                                    title: l10n.settingsClearCache,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: _clearCache,
                                  ),
                                  _buildSettingsRow(
                                    icon: Icons.info_outline,
                                    title: l10n.settingsAbout,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: _showAbout,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 2.h),
                            _settingsListEntrance(
                              index: listAnimIndex++,
                              child: SettingsMenuCard(
                                isDark: isDark,
                                secondaryTextColor: secondaryTextColor,
                                children: [
                                  _buildSettingsRow(
                                    icon: Icons.help_outline,
                                    title: l10n.settingsFaqDialogTitle,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: () => _showFaqDialog(
                                        isDark,
                                        surfaceColor,
                                        textColor,
                                        secondaryTextColor),
                                  ),
                                  _buildSettingsRow(
                                    icon: Icons.star_outline,
                                    title: l10n.rateUs,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: () async {
                                      // Opening the listing is the task's
                                      // condition; the reward task pays only
                                      // once this record exists.
                                      final opened = await RatingService()
                                          .openStoreListing()
                                          .catchError((_) => false);
                                      if (!opened) {
                                        // Nothing opened, so nothing recorded.
                                        if (context.mounted) {
                                          showAppToastError(context,
                                              l10n.settingsRateOpenFailed);
                                        }
                                        return;
                                      }
                                      try {
                                        await DramaService.instance
                                            .recordTaskEvidence('rate_app');
                                      } catch (_) {}
                                    },
                                  ),
                                  _buildSettingsRow(
                                    icon: Icons.support_agent_outlined,
                                    title: l10n.support,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: () async {
                                      try {
                                        // The support address is supplied by
                                        // the owner (LegalConfig.supportEmail).
                                        // Until it is a real address the row
                                        // says so rather than open a dead one.
                                        final addr = LegalConfig.supportEmail;
                                        if (!addr.contains('@')) {
                                          throw StateError('no support email');
                                        }
                                        final Uri emailUri =
                                            Uri(scheme: 'mailto', path: addr);
                                        final ok = await launchUrl(emailUri);
                                        if (!ok) {
                                          throw StateError('no mail app');
                                        }
                                      } catch (e) {
                                        if (context.mounted) {
                                          showAppToastError(
                                            context,
                                            l10n.settingsContactSupportFailed,
                                          );
                                        }
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 2.h),
                            _settingsListEntrance(
                              index: listAnimIndex++,
                              child:
                                  ValueListenableBuilder<PaywallAvailability>(
                                valueListenable: PaywallPreloadService
                                    .instance.availabilityNotifier,
                                builder: (context, _, __) => SettingsMenuCard(
                                  isDark: isDark,
                                  secondaryTextColor: secondaryTextColor,
                                  children: [
                                    // Restore is absent, not disabled and not
                                    // erroring, when the build has nothing to
                                    // restore against (no RevenueCat key). It is
                                    // the same flag every upgrade control uses.
                                    if (PaywallPreloadService
                                        .instance.showsUpgradeControls)
                                      _buildSettingsRow(
                                        icon: Icons.restore,
                                        title: l10n.restorePurchase,
                                        isDark: isDark,
                                        textColor: textColor,
                                        secondaryTextColor: secondaryTextColor,
                                        onTap: () async {
                                          try {
                                            showDialog(
                                              context: context,
                                              barrierDismissible: false,
                                              builder: (context) =>
                                                  const Center(
                                                child:
                                                    CircularProgressIndicator(),
                                              ),
                                            );
                                            final userProvider =
                                                Provider.of<UserProvider>(
                                                    context,
                                                    listen: false);
                                            userProvider
                                                .listenForMigrationComplete();
                                            await RevenueCatService
                                                .restorePurchases();
                                            await userProvider.refreshUser(
                                                syncProStatus: true);
                                            if (context.mounted) {
                                              Navigator.pop(context);
                                              showAppToastSuccess(
                                                context,
                                                l10n.settingsPurchasesRestoredSuccess,
                                              );
                                            }
                                          } catch (e) {
                                            if (context.mounted) {
                                              Navigator.pop(context);
                                              showAppToastError(
                                                context,
                                                l10n.settingsRestorePurchasesError(
                                                    e.toString()),
                                              );
                                            }
                                          }
                                        },
                                      ),
                                    _buildSettingsRow(
                                      icon: Icons.subscriptions,
                                      title: l10n.manageSubscriptions,
                                      isDark: isDark,
                                      textColor: textColor,
                                      secondaryTextColor: secondaryTextColor,
                                      onTap: () async {
                                        try {
                                          final String url;
                                          if (Platform.isIOS) {
                                            url =
                                                'https://apps.apple.com/account/subscriptions';
                                          } else {
                                            url =
                                                'https://play.google.com/store/account/subscriptions';
                                          }
                                          await launchUrl(
                                            Uri.parse(url),
                                            mode:
                                                LaunchMode.externalApplication,
                                          );
                                        } catch (e) {
                                          if (context.mounted) {
                                            showAppToastError(
                                              context,
                                              l10n.couldNotOpenSubscriptionPage,
                                            );
                                          }
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: 2.h),
                            _settingsListEntrance(
                              index: listAnimIndex++,
                              child: SettingsMenuCard(
                                isDark: isDark,
                                secondaryTextColor: secondaryTextColor,
                                children: [
                                  _buildSettingsRow(
                                    icon: Icons.privacy_tip_outlined,
                                    title: l10n.privacyPolicy,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: () => _openLegal(privacy: true),
                                  ),
                                  _buildSettingsRow(
                                    icon: Icons.description_outlined,
                                    title: l10n.termsOfUse,
                                    isDark: isDark,
                                    textColor: textColor,
                                    secondaryTextColor: secondaryTextColor,
                                    onTap: () => _openLegal(privacy: false),
                                  ),
                                ],
                              ),
                            ),
                            if (userProvider.isAnonymous) ...[
                              SizedBox(height: 2.h),
                              _settingsListEntrance(
                                index: listAnimIndex++,
                                child: SettingsMenuCard(
                                  isDark: isDark,
                                  secondaryTextColor: secondaryTextColor,
                                  children: [
                                    SettingsAnonAccountRow(
                                      textColor: textColor,
                                      secondaryTextColor: secondaryTextColor,
                                      onTap: _showSignInOptionsSheet,
                                    ),
                                  ],
                                ),
                              ),
                            ] else ...[
                              SizedBox(height: 2.h),
                              _settingsListEntrance(
                                index: listAnimIndex++,
                                child: SettingsMenuCard(
                                  isDark: isDark,
                                  secondaryTextColor: secondaryTextColor,
                                  children: [
                                    _buildSignedUserIdRow(
                                      isDark: isDark,
                                      textColor: textColor,
                                      secondaryTextColor: secondaryTextColor,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            SizedBox(height: 2.h),
                            _settingsListEntrance(
                              index: listAnimIndex++,
                              child: SettingsSocialContactCard(
                                isDark: isDark,
                                textColor: textColor,
                                secondaryTextColor: secondaryTextColor,
                              ),
                            ),
                            SizedBox(height: 4.h),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _settingsRowIcon(Color secondaryTextColor, IconData icon) {
    return Icon(
      icon,
      size: 20,
      color: secondaryTextColor.withValues(alpha: 0.9),
    );
  }

  Widget _compactSettingsSwitch({
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SizedBox(
      width: 46,
      height: 28,
      child: FittedBox(
        fit: BoxFit.contain,
        child: Switch.adaptive(
          value: value,
          onChanged: onChanged,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          activeTrackColor: AppTheme.accentBlue.withValues(alpha: 0.5),
          activeThumbColor: AppTheme.accentBlue,
        ),
      ),
    );
  }

  Widget _settingsRowLayout({
    required IconData icon,
    required String title,
    required Color textColor,
    required Color secondaryTextColor,
    required Widget trailing,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 20,
          height: 20,
          child: Center(
            child: _settingsRowIcon(secondaryTextColor, icon),
          ),
        ),
        SizedBox(width: 3.w),
        Expanded(
          child: Text(
            title,
            style: AppType.body(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: textColor,
              height: 1.25,
            ),
          ),
        ),
        trailing,
      ],
    );
  }

  Widget _buildSettingsSwitchRow({
    required IconData icon,
    required String title,
    required Color textColor,
    required Color secondaryTextColor,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SettingsOpacityTap(
      focusDebugLabel: 'settings_switch_$title',
      onTap: () => onChanged(!value),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
        alignment: Alignment.center,
        child: _settingsRowLayout(
          icon: icon,
          title: title,
          textColor: textColor,
          secondaryTextColor: secondaryTextColor,
          trailing: _compactSettingsSwitch(
            value: value,
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsRow({
    required IconData icon,
    required String title,
    required bool isDark,
    required Color textColor,
    required Color secondaryTextColor,
    required VoidCallback onTap,
    Widget? trailing,
    String? focusDebugLabel,
  }) {
    return SettingsOpacityTap(
      focusDebugLabel: focusDebugLabel ?? 'settings_menu_$title',
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
        alignment: Alignment.center,
        child: _settingsRowLayout(
          icon: icon,
          title: title,
          textColor: textColor,
          secondaryTextColor: secondaryTextColor,
          trailing: trailing ??
              Icon(
                Icons.chevron_right_rounded,
                color: secondaryTextColor,
                size: 20,
              ),
        ),
      ),
    );
  }

  Widget _buildSignedUserIdRow({
    required bool isDark,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    return Consumer<UserProvider>(
      builder: (context, userProvider, _) {
        final l10n = _settingsL10n(context);
        final userId = userProvider.userId ?? l10n.notSignedIn;
        final isSigned = userId != l10n.notSignedIn;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
              child: Row(
                children: [
                  _settingsRowIcon(secondaryTextColor, Icons.badge_outlined),
                  SizedBox(width: 3.w),
                  Text(
                    l10n.userId,
                    style: AppType.body(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: textColor,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: isSigned ? () => _copyUserId(userId) : null,
                    child: Text(
                      userId.length > 12 ? userId.substring(0, 12) : userId,
                      style: GoogleFonts.jetBrainsMono(
                        fontSize: 11,
                        color: secondaryTextColor,
                      ),
                    ),
                  ),
                  SizedBox(width: 1.w),
                  GestureDetector(
                    onTap: isSigned ? () => _copyUserId(userId) : null,
                    child: Icon(
                      Icons.copy_outlined,
                      color: isSigned
                          ? secondaryTextColor
                          : secondaryTextColor.withValues(alpha: 0.3),
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),
            if (isSigned) ...[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 4.w),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: (isDark ? AppTheme.dividerDark : AppTheme.dividerLight)
                      .withValues(alpha: 0.45),
                ),
              ),
              SettingsOpacityTap(
                focusDebugLabel: 'settings_sign_out',
                onTap: () async {
                  try {
                    await AuthService.instance.signOutToLogin();
                  } catch (e) {
                    if (context.mounted) {
                      showAppToastError(
                          context,
                          AuthService.instance.getAuthErrorMessage(
                              e, AppLocalizations.of(context)));
                    }
                    return;
                  }
                  if (context.mounted) {
                    Navigator.of(context)
                        .pushNamedAndRemoveUntil('/login', (_) => false);
                  }
                },
                child: Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.8.h),
                  child: Row(
                    children: [
                      Icon(
                        Icons.logout_rounded,
                        color: AppTheme.accentBlue,
                        size: 20,
                      ),
                      SizedBox(width: 3.w),
                      Text(
                        l10n.signOut,
                        style: AppType.body(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.accentBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(4.w, 0, 4.w, 2.h),
                child: Center(
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _deleteAccountBusy,
                    builder: (context, busy, _) {
                      return OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => _showDeleteAccountDialog(
                                  isDark: isDark,
                                  surfaceColor: isDark
                                      ? AppTheme.surfaceDark
                                      : AppTheme.surfaceLight,
                                  textColor: textColor,
                                  secondaryTextColor: secondaryTextColor,
                                ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFE53935),
                          disabledForegroundColor:
                              const Color(0xFFE53935).withValues(alpha: 0.5),
                          side: BorderSide(
                            color:
                                const Color(0xFFE53935).withValues(alpha: 0.55),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: 6.w,
                            vertical: 1.2.h,
                          ),
                        ),
                        child: busy
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: const Color(0xFFE53935)
                                      .withValues(alpha: 0.7),
                                ),
                              )
                            : Text(
                                l10n.deleteAccount,
                                style: AppType.body(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  /// The interface is English only for now (owner decision, Dec 3 2026). The
  /// row, the sheet and the zh locale all stay in the code for the Chinese
  /// pass; flipping this to true brings the row back with no other change.
  static const bool kShowLanguageSwitch = false;

  Widget _buildLanguageRow(
    bool isDark,
    Color textColor,
    Color secondaryTextColor,
  ) {
    if (!kShowLanguageSwitch) return const SizedBox.shrink();
    final l10n = _settingsL10n(context);

    return Consumer<LocaleProvider>(
      builder: (context, localeProvider, _) {
        final currentLanguage = localeProvider.locale?.languageCode ?? 'en';
        final languageName =
            LanguageService.instance.getLanguageName(currentLanguage);

        return _buildSettingsRow(
          icon: Icons.language_outlined,
          title: l10n.language,
          isDark: isDark,
          textColor: textColor,
          secondaryTextColor: secondaryTextColor,
          focusDebugLabel: 'settings_language',
          onTap: () => LanguageSelectionBottomSheet.show(
            context,
            onLocaleChanged: () {
              if (mounted) setState(() {});
              // Mirror the choice to the backend profile (fire-and-forget);
              // LocaleProvider/LanguageService already switched the UI locale.
              final code = Provider.of<LocaleProvider>(context, listen: false)
                      .locale
                      ?.languageCode ??
                  currentLanguage;
              () async {
                try {
                  await AccountService.instance.updateProfile(locale: code);
                } catch (e) {
                  debugPrint('⚠️ locale sync failed: $e');
                }
              }();
            },
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                languageName,
                style: AppType.body(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: secondaryTextColor,
                ),
              ),
              SizedBox(width: 1.w),
              Icon(
                Icons.chevron_right_rounded,
                color: secondaryTextColor,
                size: 20,
              ),
            ],
          ),
        );
      },
    );
  }

  void _showFaqDialog(bool isDark, Color surfaceColor, Color textColor,
      Color secondaryTextColor) {
    final l10n = _settingsL10n(context);
    final faqItems = <Map<String, String>>[
      {
        'question': l10n.settingsFaqQ1,
        'answer': l10n.settingsFaqA1,
      },
      {
        'question': l10n.settingsFaqQ2,
        'answer': l10n.settingsFaqA2,
      },
      {
        'question': l10n.settingsFaqQ3,
        'answer': l10n.settingsFaqA3,
      },
      {
        'question': l10n.settingsFaqQ4,
        'answer': l10n.settingsFaqA4,
      },
      {
        'question': l10n.settingsFaqQ6,
        'answer': l10n.settingsFaqA6,
      },
      {
        'question': l10n.settingsFaqQ7,
        'answer': l10n.settingsFaqA7,
      },
      {
        'question': l10n.settingsFaqQ8,
        'answer': l10n.settingsFaqA8,
      },
      {
        'question': l10n.settingsFaqQ9,
        'answer': l10n.settingsFaqA9,
      },
      {
        'question': l10n.settingsFaqQ10,
        'answer': l10n.settingsFaqA10,
      },
      {
        'question': l10n.settingsFaqQ11,
        'answer': l10n.settingsFaqA11,
      },
    ];

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        insetPadding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 4.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(5.w, 3.h, 2.w, 1.h),
              child: Row(
                children: [
                  // The title wraps, it never shrinks: at 200% in English
                  // "Frequently asked questions" ran past the card and pushed
                  // the close button off the screen entirely, so the dialog
                  // could not be closed by its own X. Two lines and an
                  // ellipsis keep it inside the card, and the button sits
                  // outside the flexible region so it can never be pushed.
                  Expanded(
                    child: Text(
                      l10n.settingsFaqDialogTitle,
                      // Three lines, not two: at 200% in English at 360 the
                      // two-line title ellipsised to "Frequently asked que...".
                      // At 100% it is one line and at 480 two, so only the
                      // tightest case changes, and the body already scrolls.
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon:
                        Icon(Icons.close, color: secondaryTextColor, size: 22),
                    splashRadius: 20,
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(5.w, 0, 5.w, 3.h),
                child: _FaqExpansionList(
                  faqItems: faqItems,
                  isDark: isDark,
                  textColor: textColor,
                  secondaryTextColor: secondaryTextColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _copyUserId(String userId) {
    final l10n = _settingsL10n(context);
    Clipboard.setData(ClipboardData(text: userId));
    showBottomToast(
      context,
      l10n.userIdCopiedToClipboard,
      icon: Icons.check_circle_outline,
      aboveBottomNav: 32,
    );
  }

  Future<void> _showDeleteAccountDialog({
    required bool isDark,
    required Color surfaceColor,
    required Color textColor,
    required Color secondaryTextColor,
  }) async {
    // Type-to-confirm dialog (upgraded from the old one-tap confirm):
    // the user must type DELETE; email users may supply their password
    // for re-authentication.
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final isEmailUser = !userProvider.isAnonymous &&
        (userProvider.user?.email?.isNotEmpty ?? false);
    await DeleteAccountDialog.show(
      context,
      showPasswordField: isEmailUser,
      onConfirm: (password) => _performAccountDeletion(password: password),
    );
  }

  Future<void> _performAccountDeletion({String? password}) async {
    if (_deleteAccountBusy.value) return;
    _deleteAccountBusy.value = true;
    final l10n = _settingsL10n(context);
    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      final success = await AuthService.instance.deleteAccount(
        password: password,
        profile: userProvider.user,
      );
      if (!mounted) return;
      if (success) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/login',
          (route) => false,
        );
      } else {
        showAppToastError(context, l10n.deleteAccountFailed);
      }
    } catch (e) {
      if (mounted) {
        showAppToastError(
          context,
          AuthService.instance
              .getAuthErrorMessage(e, AppLocalizations.of(context)),
        );
      }
    } finally {
      _deleteAccountBusy.value = false;
    }
  }

  // ── Account-settings helpers (playback / cache / about / legal) ────────

  void _openLegal({required bool privacy}) {
    // The row names one document, so it opens that document. It used to push
    // the hub ('/legal') for both rows, which made "Privacy policy" and
    // "Terms of use" the same screen and left the viewer to find the right
    // one in a list.
    try {
      Navigator.of(context)
          .pushNamed(privacy ? LegalRoutes.privacy : LegalRoutes.terms);
      return;
    } catch (_) {
      // '/legal' route not registered yet — fall back to the configured
      // legal URLs so the row is never dead.
    }
    if (privacy) {
      LegalUrlLauncher.openPrivacy(context);
    } else {
      LegalUrlLauncher.openTerms(context);
    }
  }

  // ── Round 5 luxury settings (protection / app lock) ─────────────────

  String _protectionLabel(AppLocalizations l10n, ProtectionLevel level) =>
      switch (level) {
        ProtectionLevel.off => l10n.offLabel,
        ProtectionLevel.playerOnly => l10n.settingsProtectionPlayerOnly,
        ProtectionLevel.wholeApp => l10n.settingsProtectionWholeApp,
      };

  Future<void> _showProtectionPicker() async {
    final l10n = _settingsL10n(context);
    final current = LuxurySettingsService.instance.protectionLevel;
    final picked = await showModalBottomSheet<ProtectionLevel>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final level in ProtectionLevel.values)
              ListTile(
                title: Text(_protectionLabel(l10n, level)),
                subtitle: Text(
                  switch (level) {
                    ProtectionLevel.off => l10n.settingsProtectionOffDesc,
                    ProtectionLevel.playerOnly =>
                      l10n.settingsProtectionPlayerOnlyDesc,
                    ProtectionLevel.wholeApp =>
                      l10n.settingsProtectionWholeAppDesc,
                  },
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: level == current
                    ? const Icon(Icons.check_circle_rounded)
                    : null,
                onTap: () => Navigator.pop(sheetContext, level),
              ),
          ],
        ),
      ),
    );
    if (picked == null || picked == current || !mounted) return;
    await LuxurySettingsService.instance.setProtectionLevel(picked);
    // Apply immediately: whole-app turns the secure flag on now; the
    // other levels clear it here and let the player apply its own.
    await ContentProtectionService.instance
        .setSecure(picked == ProtectionLevel.wholeApp);
    if (mounted) setState(() {});
  }

  /// Numeric PIN entry dialog. Returns the PIN, or null when cancelled.
  Future<String?> _promptPin({
    required String title,
    String? subtitle,
  }) async {
    final l10n = _settingsL10n(context);
    final controller = TextEditingController();
    var error = '';
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (subtitle != null) ...[
                Text(subtitle,
                    style: const TextStyle(
                        fontSize: 13,
                        fontFamily: AppType.bodyFamily,
                        fontFamilyFallback: AppType.fallback)),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: l10n.settingsPinHint,
                  errorText: error.isEmpty ? null : error,
                ),
                onChanged: (_) {
                  if (error.isNotEmpty) setDlg(() => error = '');
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                final pin = controller.text.trim();
                if (!AppLockService.isValidPinFormat(pin)) {
                  setDlg(() => error = l10n.settingsPinEnterError);
                  return;
                }
                Navigator.pop(ctx, pin);
              },
              child: Text(l10n.paywallGotIt),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _verifyAppLockPin(String title) async {
    final pin = await _promptPin(title: title);
    if (pin == null) return false;
    final ok = await AppLockService.instance.verifyPin(pin);
    if (!ok && mounted) {
      showAppToastError(context, _settingsL10n(context).settingsPinIncorrect);
    }
    return ok;
  }

  Future<void> _setupAppLockPin() async {
    final l10n = _settingsL10n(context);
    final pin = await _promptPin(
      title: l10n.settingsPinCreateTitle,
      subtitle: l10n.settingsPinCreateSubtitle,
    );
    if (pin == null || !mounted) return;
    final confirm = await _promptPin(
      title: l10n.settingsPinConfirmTitle,
      subtitle: l10n.settingsPinConfirmSubtitle,
    );
    if (confirm == null || !mounted) return;
    if (confirm != pin) {
      showAppToastError(context, l10n.settingsPinMismatch);
      return;
    }
    final ok = await AppLockService.instance.createPin(pin);
    if (!mounted) return;
    if (!ok) {
      showAppToastError(context, l10n.settingsPinSaveFailed);
      return;
    }
    await LuxurySettingsService.instance.setAppLockEnabled(true);
    await _refreshAppLockState();
    if (mounted) {
      setState(() {});
      showAppToastSuccess(context, l10n.settingsAppLockOn);
    }
  }

  Future<void> _showAppLockSheet() async {
    final l10n = _settingsL10n(context);
    final enabled = LuxurySettingsService.instance.appLockEnabled;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_appLockHasPin)
              ListTile(
                leading: const Icon(Icons.pin_rounded),
                title: Text(l10n.settingsAppLockSetup),
                subtitle: Text(l10n.settingsAppLockSetupSubtitle),
                onTap: () => Navigator.pop(sheetContext, 'setup'),
              ),
            if (_appLockHasPin && !enabled)
              ListTile(
                leading: const Icon(Icons.lock_rounded),
                title: Text(l10n.settingsAppLockTurnOn),
                onTap: () => Navigator.pop(sheetContext, 'enable'),
              ),
            if (_appLockHasPin && enabled)
              ListTile(
                leading: const Icon(Icons.lock_open_rounded),
                title: Text(l10n.settingsAppLockTurnOff),
                onTap: () => Navigator.pop(sheetContext, 'disable'),
              ),
            if (_appLockHasPin) ...[
              ListTile(
                leading: const Icon(Icons.password_rounded),
                title: Text(l10n.settingsPinChange),
                onTap: () => Navigator.pop(sheetContext, 'change'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: Text(l10n.settingsPinRemove),
                onTap: () => Navigator.pop(sheetContext, 'remove'),
              ),
            ],
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'setup':
        await _setupAppLockPin();
      case 'enable':
        await LuxurySettingsService.instance.setAppLockEnabled(true);
        if (mounted) {
          setState(() {});
          showAppToastSuccess(context, l10n.settingsAppLockOn);
        }
      case 'disable':
        if (await _verifyAppLockPin(l10n.settingsPinEnterToTurnOff)) {
          await LuxurySettingsService.instance.setAppLockEnabled(false);
          if (mounted) setState(() {});
        }
      case 'change':
        if (await _verifyAppLockPin(l10n.settingsPinEnterCurrent)) {
          await _setupAppLockPin();
        }
      case 'remove':
        if (await _verifyAppLockPin(l10n.settingsPinEnterToRemove)) {
          await AppLockService.instance.clearPin();
          await LuxurySettingsService.instance.setAppLockEnabled(false);
          await _refreshAppLockState();
          if (mounted) setState(() {});
        }
    }
  }

  Future<void> _setAutoplay(bool value) async {
    setState(() => _autoplayOverride = value);
    try {
      await AccountService.instance.updateProfile(autoplayNext: value);
      if (mounted) {
        await Provider.of<UserProvider>(context, listen: false).refreshUser();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _autoplayOverride = null);
        showAppToastError(
            context, _settingsL10n(context).settingsAutoplaySaveFailed);
      }
    }
  }

  Future<void> _clearCache() async {
    var freed = 0;
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      final dir = await getTemporaryDirectory();
      if (await dir.exists()) {
        await for (final entity in dir.list(recursive: true)) {
          if (entity is File) {
            try {
              await entity.delete();
              freed++;
            } catch (_) {}
          }
        }
      }
      if (mounted) {
        final l10n = _settingsL10n(context);
        showAppToastSuccess(
          context,
          freed > 0
              ? l10n.settingsCacheClearedFiles(freed)
              : l10n.settingsCacheCleared,
        );
      }
    } catch (e) {
      if (mounted) {
        showAppToastError(
            context, _settingsL10n(context).settingsCacheClearFailed);
      }
    }
  }

  Future<void> _showAbout() async {
    final l10n = _settingsL10n(context);
    // The platform answer is the real one. When the platform cannot be asked
    // (a stripped build, a missing plugin) the dialog still opens and states
    // the version this build was cut as, instead of the tap doing nothing.
    PackageInfo info;
    try {
      info = await PackageInfo.fromPlatform();
    } catch (_) {
      final fallback = kAppVersionFallback.split('+');
      info = PackageInfo(
        appName: 'HERO DRAMA',
        packageName: 'com.shortdrama.watch',
        version: fallback.first,
        buildNumber: fallback.length > 1 ? fallback.last : '',
      );
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(info.appName.isNotEmpty ? info.appName : 'HERO DRAMA'),
        content: Text(
          // The generator emits settingsAboutVersion(String build, String version):
          // build first. Passing (version, buildNumber) printed them swapped -
          // "版本 36（构建 1.1.10）" - and both are Strings, so nothing but this
          // test catches the order.
          l10n.settingsAboutVersion(info.version, info.buildNumber),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.paywallGotIt),
          ),
        ],
      ),
    );
  }

  Future<void> _handleGoogleSignIn() async {
    if (_signInSheetGoogleBusy.value) return;
    _signInSheetGoogleBusy.value = true;
    try {
      final success = await AuthService.instance.signInWithGoogle();
      if (!mounted) return;
      final l10n = _settingsL10n(context);
      if (success) {
        showAppToastSuccess(context, l10n.successfullySignedInWithGoogle);
        await Provider.of<UserProvider>(context, listen: false)
            .refreshUser(syncProStatus: true);
        if (!mounted) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      } else {
        showAppToastError(context, l10n.googleSignInCancelledOrFailed);
      }
    } catch (e) {
      if (mounted) {
        showAppToastError(
          context,
          AuthService.instance
              .getAuthErrorMessage(e, AppLocalizations.of(context)),
        );
      }
    } finally {
      _signInSheetGoogleBusy.value = false;
    }
  }

  Future<void> _handleAppleSignIn() async {
    if (_signInSheetAppleBusy.value) return;
    if (!Platform.isIOS && !Platform.isMacOS) {
      if (mounted) {
        final l10n = _settingsL10n(context);
        showAppToastError(context, l10n.appleSignInOnlyAvailableOnIOS);
      }
      return;
    }
    _signInSheetAppleBusy.value = true;
    try {
      final success = await AuthService.instance.signInWithApple();
      if (!mounted) return;
      final l10n = _settingsL10n(context);
      if (success) {
        showAppToastSuccess(context, l10n.successfullySignedInWithApple);
        await Provider.of<UserProvider>(context, listen: false)
            .refreshUser(syncProStatus: true);
        if (!mounted) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      } else {
        showAppToastError(context, l10n.appleSignInCancelledOrFailed);
      }
    } catch (e) {
      if (mounted) {
        showAppToastError(
          context,
          AuthService.instance
              .getAuthErrorMessage(e, AppLocalizations.of(context)),
        );
      }
    } finally {
      _signInSheetAppleBusy.value = false;
    }
  }
}

class _FaqExpansionList extends StatefulWidget {
  final List<Map<String, String>> faqItems;
  final bool isDark;
  final Color textColor;
  final Color secondaryTextColor;

  const _FaqExpansionList({
    required this.faqItems,
    required this.isDark,
    required this.textColor,
    required this.secondaryTextColor,
  });

  @override
  State<_FaqExpansionList> createState() => _FaqExpansionListState();
}

class _FaqExpansionListState extends State<_FaqExpansionList> {
  int? _expandedIndex;

  @override
  Widget build(BuildContext context) {
    final dividerColor =
        widget.isDark ? AppTheme.dividerDark : AppTheme.dividerLight;

    return Column(
      children: List.generate(widget.faqItems.length, (index) {
        final item = widget.faqItems[index];
        final isExpanded = _expandedIndex == index;
        final isLast = index == widget.faqItems.length - 1;

        return Column(
          children: [
            InkWell(
              onTap: () {
                setState(() {
                  _expandedIndex = isExpanded ? null : index;
                });
              },
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 2.h),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item['question']!,
                        style: AppType.body(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: widget.textColor,
                        ),
                      ),
                    ),
                    SizedBox(width: 3.w),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: widget.isDark
                              ? Colors.white.withValues(alpha: 0.1)
                              : Colors.black.withValues(alpha: 0.08),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.keyboard_arrow_down,
                          color: widget.secondaryTextColor,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedCrossFade(
              firstChild: const SizedBox.shrink(),
              secondChild: Padding(
                padding: EdgeInsets.only(bottom: 2.h, right: 10.w),
                child: Text(
                  item['answer']!,
                  style: AppType.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: widget.secondaryTextColor,
                    height: 1.5,
                  ),
                ),
              ),
              crossFadeState: isExpanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 200),
            ),
            if (!isLast)
              Divider(
                height: 1,
                thickness: 1,
                color: dividerColor.withValues(alpha: 0.3),
              ),
          ],
        );
      }),
    );
  }
}
