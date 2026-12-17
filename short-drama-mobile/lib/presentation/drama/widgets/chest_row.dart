import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/drama/reward_models.dart';

/// Horizontal row of milestone treasure chests.
///
/// States: locked (lock icon, "watch N episodes"), unlocked-unclaimed
/// (pulsing glow + Claim button), claimed (dimmed + check).
class ChestRow extends StatelessWidget {
  const ChestRow({super.key, required this.chests, required this.onClaim});

  final List<ChestState> chests;
  final Future<void> Function(ChestState chest) onClaim;

  @override
  Widget build(BuildContext context) {
    // The strip used to be a fixed 17.h around cards whose content grows, and
    // the claimable card - icon, coin line, Claim button - was already taller
    // than that at 100%: the Column overflowed by 6.6 px on a 320x568 phone and
    // the button was painted outside the strip. A height computed from a list of
    // parts cannot know what a Material button actually measures, so the strip
    // no longer computes its height at all: it takes the tallest card's.
    //
    // IntrinsicHeight around the Row, inside the horizontal scroll view, gives
    // the strip exactly the height the cards need at whatever text scale is in
    // force, and the cards stretch to share it. Nothing is clipped at any scale,
    // and there is no design number left to drift from.
    // At 200% text three cards do not fit across 320 dp: the label wrapped to
    // three lines and tore the word "episodes" in half ("episode" / "s"). The
    // label is not shortened and the font is not shrunk - the layout gives way:
    // above 1.75x text the chests stack one per row at full width, where the
    // label sits on one line.
    final stacked = MediaQuery.textScalerOf(context).scale(1.0) >= 1.75;
    if (stacked) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: 4.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < chests.length; i++) ...[
              if (i > 0) SizedBox(height: 1.h),
              _ChestCard(
                  chest: chests[i], onClaim: onClaim, fullWidth: true),
            ],
          ],
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < chests.length; i++) ...[
              if (i > 0) SizedBox(width: 2.5.w),
              _ChestCard(chest: chests[i], onClaim: onClaim),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChestCard extends StatefulWidget {
  const _ChestCard(
      {required this.chest, required this.onClaim, this.fullWidth = false});

  final ChestState chest;
  final Future<void> Function(ChestState chest) onClaim;
  final bool fullWidth;

  @override
  State<_ChestCard> createState() => _ChestCardState();
}

class _ChestCardState extends State<_ChestCard> {
  bool _busy = false;

  Future<void> _claim() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onClaim(widget.chest);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chest = widget.chest;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final subColor = textColor.withValues(alpha: 0.55);
    final claimable = chest.unlocked && !chest.claimed;

    final icon = chest.claimed
        ? Icons.check_circle
        : claimable
            ? Icons.card_giftcard
            : Icons.lock_outline;
    final iconColor = chest.claimed
        ? AppTheme.success
        : claimable
            ? const Color(0xFFFFB300)
            : subColor;

    final card = Container(
      width: widget.fullWidth ? double.infinity : 30.w,
      padding: EdgeInsets.all(2.5.w),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.cardDarkBlue : AppTheme.cardLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: claimable
              ? const Color(0xFFFFB300).withValues(alpha: 0.65)
              : textColor.withValues(alpha: 0.06),
          width: claimable ? 1.4 : 1,
        ),
      ),
      child: Opacity(
        opacity: chest.claimed ? 0.55 : 1,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: 8.w),
            SizedBox(height: 0.7.h),
            Text(
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).chestCoins(chest.coins),
              style: TextStyle(
                color: textColor,
                fontSize: 10.5.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 0.3.h),
            if (chest.claimed)
              Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).rewardClaimed,
                  style: TextStyle(color: subColor, fontSize: 8.5.sp))
            else if (claimable)
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: 3.4.h),
                child: ElevatedButton(
                  onPressed: _busy ? null : _claim,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFB300),
                    foregroundColor: Colors.black87,
                    padding: EdgeInsets.symmetric(horizontal: 3.w),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).rewardClaim,
                    style:
                        TextStyle(fontSize: 9.sp, fontWeight: FontWeight.w800),
                  ),
                ),
              )
            else
              Text(
                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).chestWatchEpisodes(chest.threshold),
                textAlign: TextAlign.center,
                style: TextStyle(color: subColor, fontSize: 8.5.sp),
              ),
          ],
        ),
      ),
    );

    if (!claimable) return card;
    return _PulsingGlow(child: card);
  }
}

/// Soft scale + glow pulse that draws the eye to a claimable chest.
class _PulsingGlow extends StatefulWidget {
  const _PulsingGlow({required this.child});

  final Widget child;

  @override
  State<_PulsingGlow> createState() => _PulsingGlowState();
}

class _PulsingGlowState extends State<_PulsingGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        return Transform.scale(
          scale: 1 + t * 0.03,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFB300)
                      .withValues(alpha: 0.18 + t * 0.22),
                  blurRadius: 14 + t * 10,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
