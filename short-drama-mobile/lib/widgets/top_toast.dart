import 'package:flutter/material.dart';
import '../core/app_export.dart';
import '../theme/typography.dart';

/// App-styled toast: a frosted card (surface + accent border + status icon
/// chip), matching the app's card language rather than a flat coloured pill.
///
/// Shown at the bottom of the screen, above the bottom inset. Scaffold lifts a
/// floating snack bar above the bottom navigation and any floating action
/// button, so one placement works on every screen.
void showAppToast(
  BuildContext context, {
  required String message,
  Color? backgroundColor,
  IconData? icon,
  Duration duration = const Duration(seconds: 3),
  /// Distance from the bottom of the screen. Null keeps the app's one
  /// placement (24 above the bottom inset) on every screen that does not own
  /// the space under it. Only a screen with its own control down there - the
  /// player's scrubber - passes one.
  double? bottomOffset,
}) {
  final accent = backgroundColor ?? AppTheme.accentBlue;
  final isDark = Theme.of(context).brightness == Brightness.dark;

  final bottomInset = MediaQuery.of(context).padding.bottom;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: _ToastCard(
            message: message, accent: accent, icon: icon, isDark: isDark),
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(
            bottom: bottomOffset ?? (24 + bottomInset), left: 16, right: 16),
        duration: duration,
      ),
    );
}

void showAppToastSuccess(BuildContext context, String message) {
  showAppToast(context,
      message: message,
      backgroundColor: AppTheme.success,
      icon: Icons.check_circle_rounded);
}

/// The companion's line, which is a character talking, not the app reporting.
///
/// It used to go through showAppToastInfo, and that paints with the operator
/// accent - crimson by default, the same colour the app uses for errors. On the
/// player that made a friendly line ("Wait, something feels off here.") read as
/// a failure banner, which is how it was logged as a defect during the sweep.
/// Warm gold, a speech icon, and no info glyph.
void showCompanionToast(BuildContext context, String message,
    {double? bottomOffset}) {
  showAppToast(context,
      message: message,
      backgroundColor: const Color(0xFFC9A24A),
      icon: Icons.chat_bubble_outline_rounded,
      duration: const Duration(seconds: 4),
      bottomOffset: bottomOffset);
}

void showAppToastError(BuildContext context, String message) {
  showAppToast(context,
      message: message,
      backgroundColor: AppTheme.error,
      icon: Icons.error_rounded);
}

void showAppToastInfo(BuildContext context, String message,
    {Duration? duration, double? bottomOffset}) {
  showAppToast(context,
      message: message,
      backgroundColor: AppTheme.accentBlue,
      icon: Icons.info_rounded,
      duration: duration ?? const Duration(seconds: 3),
      bottomOffset: bottomOffset);
}

/// Shared toast body used by both the SnackBar and Overlay variants.
///
/// Styles reference AppType.bodyFamily directly rather than
/// GoogleFonts.inter(): the google_fonts call re-registers the bundled Inter
/// files through FontLoader, whose async completion makes the engine post a
/// fontsChange message that can strand a transient frame callback on any
/// attached text (see language_selection_bottom_sheet.dart).
class _ToastCard extends StatelessWidget {
  const _ToastCard({
    required this.message,
    required this.accent,
    required this.isDark,
    this.icon,
  });

  final String message;
  final Color accent;
  final bool isDark;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? AppTheme.cardDarkBlue : Colors.white;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;

    return Material(
      color: Colors.transparent,
      child: Container(
        // Named so a screen that has to place the toast around its own control
        // can measure the card's real box, and so the test that guards the
        // player's placement measures the card rather than the snack bar's
        // full-bleed overlay box.
        key: const Key('app_toast'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.16),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icon ?? Icons.info_rounded, color: accent, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontFamily: AppType.bodyFamily,
                  fontFamilyFallback: AppType.fallback,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom floating toast.
void showBottomToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.info_outline,
  Duration duration = const Duration(seconds: 2),
  double aboveBottomNav = 72,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bottomInset = MediaQuery.of(context).padding.bottom;

  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon,
                color: isDark ? AppTheme.accentBlueLight : Colors.white,
                size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontFamily: AppType.bodyFamily,
                  fontFamilyFallback: AppType.fallback,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isDark ? AppTheme.textPrimaryDark : Colors.white,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isDark
            ? AppTheme.cardDarkBlue.withValues(alpha: 0.96)
            : AppTheme.textPrimaryLight.withValues(alpha: 0.92),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(
            left: 16, right: 16, bottom: aboveBottomNav + bottomInset),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        duration: duration,
      ),
    );
}

