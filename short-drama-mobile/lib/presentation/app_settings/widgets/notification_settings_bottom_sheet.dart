import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../theme/typography.dart';
import '../../../l10n/app_localizations.dart';
import '../../../services/account_service.dart';
import '../../../services/onesignal_service.dart';
import '../../../services/drama/drama_service.dart';

/// D4 hardening (V2 audit): never force-unwrap the localization lookup on
/// the settings path — fall back to English via the generated lookup when
/// the active locale lacks ARB coverage.
AppLocalizations _safeL10n(BuildContext context) =>
    AppLocalizations.of(context) ??
    lookupAppLocalizations(const Locale('en'));


class NotificationSettingsBottomSheet extends StatefulWidget {
  const NotificationSettingsBottomSheet({super.key});

  static Future<bool?> show(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppTheme.elevatedPanelBackground(isDark),
      shape: AppTheme.settingsSheetShape,
      builder: (_) => const NotificationSettingsBottomSheet(),
    );
  }

  @override
  State<NotificationSettingsBottomSheet> createState() =>
      _NotificationSettingsBottomSheetState();
}

class _NotificationSettingsBottomSheetState
    extends State<NotificationSettingsBottomSheet> {
  bool _enabled = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadEnabledState();
  }

  Future<void> _loadEnabledState() async {
    await OneSignalService.ready;
    if (!mounted) return;
    setState(() => _enabled = OneSignalService.isEnabled);
  }

  Future<void> _toggle(bool value) async {
    if (_loading) return;
    setState(() => _loading = true);
    bool effective = value;
    if (value) {
      effective = await OneSignalService.enable();
    } else {
      await OneSignalService.disable();
      effective = false;
    }
    // OneSignal enable/disable already mirrors the choice to the
    // SharedPreferences 'notifications_enabled' key the app reads.
    // Also persist it to the backend profile (PATCH /auth/me) —
    // fire-and-forget: the local + OneSignal state is already correct.
    () async {
      try {
        await AccountService.instance
            .updateProfile(notificationsEnabled: effective);
      } catch (_) {}
      // The "Turn on notifications" reward task pays only after this record,
      // and the record is only written when the switch really ended up on.
      if (effective) {
        try {
          await DramaService.instance
              .recordTaskEvidence('enable_notifications');
        } catch (_) {}
      }
    }();
    if (mounted) {
      setState(() {
        _enabled = effective;
        _loading = false;
      });
    }
  }

  Widget _compactSwitch({
    required bool value,
    required ValueChanged<bool>? onChanged,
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

  @override
  Widget build(BuildContext context) {
    final l10n = _safeL10n(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? AppTheme.dividerDark : AppTheme.dividerLight;
    final primaryText =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final secondaryText =
        isDark ? AppTheme.textSecondaryDark : AppTheme.textSecondaryLight;
    final rowBackground = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.black.withValues(alpha: 0.03);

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
                  l10n.notifications,
                  style: AppType.body(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                ),
                SizedBox(height: 0.6.h),
                Text(
                  l10n.notificationSettingsDescription,
                  textAlign: TextAlign.center,
                  style: AppType.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: secondaryText,
                  ),
                ),
                SizedBox(height: 2.h),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _loading ? null : () => _toggle(!_enabled),
                    child: Ink(
                      padding: EdgeInsets.symmetric(
                        horizontal: 4.w,
                        vertical: 1.4.h,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: rowBackground,
                        border: Border.all(
                          color: dividerColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(
                            _enabled
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_off_outlined,
                            color: primaryText.withValues(alpha: 0.9),
                            size: 22,
                          ),
                          SizedBox(width: 3.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.pushNotifications,
                                  style: AppType.body(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: primaryText,
                                  ),
                                ),
                                SizedBox(height: 0.3.h),
                                Text(
                                  _enabled
                                      ? l10n.notificationsEnabled
                                      : l10n.notificationsDisabledShort,
                                  style: AppType.body(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    color: secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_loading)
                            SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: primaryText.withValues(alpha: 0.7),
                              ),
                            )
                          else
                            _compactSwitch(
                              value: _enabled,
                              onChanged: _toggle,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
