import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../theme/typography.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/drama/reward_models.dart';
import 'coin_balance_header.dart';

/// The 7-day daily check-in strip with a claim button.
class DailyCheckinStrip extends StatelessWidget {
  const DailyCheckinStrip({
    super.key,
    required this.days,
    required this.bonusCoins,
    this.onBonus,
  });

  final List<CheckinDay> days;

  /// Coins granted for watching the rewarded ad (from Remote Config).
  final int bonusCoins;

  /// Triggers the rewarded-ad → grant-coins flow.
  final Future<void> Function()? onBonus;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: isDark ? Colors.transparent : AppTheme.cardLight,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(
            color: isDark ? AppTheme.hairline : AppTheme.hairlineLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).checkinTitle,
            style: AppType.display(
              fontSize: 21,
              color: textColor,
              height: 1.15,
              letterSpacing: -0.2,
            ),
          ),
          SizedBox(height: 1.5.h),
          Row(
            children: [
              for (final d in days)
                Expanded(child: _DayTile(day: d, textColor: textColor)),
            ],
          ),
          SizedBox(height: 1.8.h),
          // The rewarded-ad bonus is gone from the store build: the app ships
          // with no ad SDK, so a button that promises coins for a video would
          // be a dead control. The strip keeps the streak, which is the part
          // that earns without an ad.
          if (onBonus != null)
            _BonusCoinsButton(coins: bonusCoins, onPressed: onBonus),
        ],
      ),
    );
  }
}

/// Gold "+N Bonus Coins" button that plays a rewarded ad. Presses give tactile
/// feedback — a subtle scale-down + fade — and it shows a spinner while busy.
class _BonusCoinsButton extends StatefulWidget {
  const _BonusCoinsButton({required this.coins, this.onPressed});

  final int coins;
  final Future<void> Function()? onPressed;

  @override
  State<_BonusCoinsButton> createState() => _BonusCoinsButtonState();
}

class _BonusCoinsButtonState extends State<_BonusCoinsButton> {
  bool _pressed = false;
  bool _busy = false;

  void _setPressed(bool value) {
    if (mounted && !_busy) setState(() => _pressed = value);
  }

  Future<void> _handleTap() async {
    if (_busy || widget.onPressed == null) return;
    setState(() {
      _busy = true;
      _pressed = false;
    });
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: _handleTap,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.85 : 1.0,
          duration: const Duration(milliseconds: 120),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: 1.4.h),
            decoration: BoxDecoration(
              // Chic: the claim button is the site's brass button, flat.
              color: AppTheme.brassOn(context),
              borderRadius: BorderRadius.circular(999),
            ),
            child: _busy
                ? const Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF1C1408),
                      ),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.smart_display_rounded,
                        color: const Color(0xFF1C1408),
                        size: 5.w,
                      ),
                      SizedBox(width: 2.w),
                      Text(
                        (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).checkinBonusCoins(widget.coins),
                        style: TextStyle(
                          color: const Color(0xFF1C1408),
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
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

class _DayTile extends StatelessWidget {
  const _DayTile({required this.day, required this.textColor});

  final CheckinDay day;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final highlight = day.isToday;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 0.5.w),
      padding: EdgeInsets.symmetric(vertical: 1.h, horizontal: 0.5.w),
      decoration: BoxDecoration(
        color: highlight
            ? AppTheme.brass.withValues(alpha: 0.14)
            : (day.claimed
                ? AppTheme.brass.withValues(alpha: 0.06)
                : Colors.transparent),
        borderRadius: BorderRadius.circular(AppTheme.radiusPoster),
      ),
      // The edge is painted in the foreground: a border in `decoration` eats
      // 2 px of the content box, which is exactly what clipped "+10" and
      // "Day 1" on the one tile that carries it.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusPoster),
        border: Border.all(
          color: highlight ? AppTheme.brass : AppTheme.hairline,
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Opacity(
            opacity: day.claimed && !highlight ? 0.5 : 1,
            child: const CoinGlyph(size: 22),
          ),
          SizedBox(height: 0.6.h),
          Text(
            '+${day.coins}',
            style: TextStyle(
              // The highlight is a faint brass tint now, not a solid yellow
              // block, so its text has to be light like every other tile.
              color: highlight ? AppTheme.bone : textColor,
              fontSize: 8.5.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 0.2.h),
          Text(
            (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).checkinDay(day.dayIndex),
            style: TextStyle(
              color: highlight
                  ? AppTheme.brass
                  : textColor.withValues(alpha: 0.5),
              fontSize: 7.sp,
            ),
          ),
          if (day.claimed && !highlight)
            const Icon(Icons.check_circle, size: 10, color: Color(0xFFFFB300)),
        ],
      ),
    );
  }
}
