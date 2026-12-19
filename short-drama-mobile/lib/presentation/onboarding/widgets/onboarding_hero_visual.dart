import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../l10n/app_localizations.dart';

/// Hero treatments for the onboarding pages — all drawn from the drama
/// product itself: poster art, the episode player, continue watching and
/// the coin economy. (Replaces the radio/podcast treatments — circular
/// album-art crop, broadcast ring, audio waveform + 'LIVE' label — that the
/// template this app was built from shipped on the live flow.)
enum OnboardingHeroType { welcome, episode, continueWatching, rewards }

class OnboardingHeroVisual extends StatefulWidget {
  const OnboardingHeroVisual({
    super.key,
    required this.type,
    required this.imageAsset,
    required this.pageKey,
  });

  final OnboardingHeroType type;
  final String imageAsset;
  final int pageKey;

  @override
  State<OnboardingHeroVisual> createState() => _OnboardingHeroVisualState();
}

class _OnboardingHeroVisualState extends State<OnboardingHeroVisual>
    with TickerProviderStateMixin {
  late AnimationController _enterController;
  late AnimationController _loopController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<double> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
  }

  @override
  void didUpdateWidget(OnboardingHeroVisual oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageKey != widget.pageKey) {
      _enterController.reset();
      _enterController.forward();
    }
  }

  void _setupAnimations() {
    _enterController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _loopController = AnimationController(
      duration: const Duration(milliseconds: 2400),
      vsync: this,
    )..repeat();

    _scaleAnimation = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOutBack),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<double>(begin: 24, end: 0).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOutCubic),
    );

    _enterController.forward();
  }

  @override
  void dispose() {
    _enterController.dispose();
    _loopController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_enterController, _loopController]),
      builder: (context, child) {
        return Opacity(
          opacity: _fadeAnimation.value,
          child: Transform.translate(
            offset: Offset(0, _slideAnimation.value),
            child: Transform.scale(
              scale: _scaleAnimation.value,
              child: child,
            ),
          ),
        );
      },
      child: SizedBox(
        width: 78.w,
        height: 42.h,
        child: Stack(
          alignment: Alignment.center,
          children: [
            _buildImage(),
            ..._buildOverlays(),
          ],
        ),
      ),
    );
  }

  Widget _buildImage() {
    if (widget.type == OnboardingHeroType.rewards) {
      return _buildCoinMedallion();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Image.asset(
        widget.imageAsset,
        width: 78.w,
        height: 42.h,
        fit: BoxFit.cover,
      ),
    );
  }

  /// The coin page's hero is the app's own coin art on a soft gold glow —
  /// the same coin the rewards and unlock surfaces use — with a gentle
  /// breathing pulse from the loop controller.
  Widget _buildCoinMedallion() {
    final pulse = 0.5 + 0.5 * math.sin(_loopController.value * 2 * math.pi);
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 52.w,
            height: 52.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFFFD700)
                      .withValues(alpha: 0.10 + pulse * 0.08),
                  const Color(0xFFFFD700).withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          Transform.scale(
            scale: 0.96 + pulse * 0.05,
            child: Image.asset(
              widget.imageAsset,
              width: 30.w,
              height: 30.w,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildOverlays() {
    switch (widget.type) {
      case OnboardingHeroType.welcome:
        return [_buildWelcomeBadge()];
      case OnboardingHeroType.episode:
        return [_buildEpisodeChip(), _buildEpisodeProgress()];
      case OnboardingHeroType.continueWatching:
        return [_buildBookmarkChip(), _buildContinueBar()];
      case OnboardingHeroType.rewards:
        return [_buildRewardsPill()];
    }
  }

  Widget _buildWelcomeBadge() {
    return Positioned(
      bottom: 2.h,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.2.h),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          border:
              Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.emoji_events_rounded,
                    color: const Color(0xFFFFD700), size: 16.sp),
                SizedBox(width: 1.5.w),
                Text(
                  (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).onboardingHeroThousandsOfDramas,
                  style: TextStyle(
                    color: const Color(0xFFFFD700),
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(width: 1.5.w),
                Icon(Icons.emoji_events_rounded,
                    color: const Color(0xFFFFD700), size: 16.sp),
              ],
            ),
            SizedBox(height: 0.6.h),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                5,
                (_) => Icon(Icons.star_rounded,
                    color: const Color(0xFFFFD700), size: 14.sp),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Episode treatment: an episode-number chip over the poster, in the
  /// player's own visual language.
  Widget _buildEpisodeChip() {
    return Positioned(
      top: 2.h,
      left: 4.w,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 2.5.w, vertical: 0.6.h),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.play_arrow_rounded, color: Colors.white, size: 12.sp),
            SizedBox(width: 1.w),
            Text(
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).onbHeroEpisode12,
              style: TextStyle(
                color: Colors.white,
                fontSize: 10.sp,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The player's progress track, resting at a mid-episode position.
  Widget _buildEpisodeProgress() {
    return Positioned(
      left: 4.w,
      right: 4.w,
      bottom: 2.5.h,
      child: Container(
        height: 4,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(999),
        ),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: 0.42,
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.accentBlue,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBookmarkChip() {
    return Positioned(
      top: 2.h,
      right: 4.w,
      child: Container(
        width: 9.w,
        height: 9.w,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: 0.55),
          border: Border.all(
            color: const Color(0xFFFFD700).withValues(alpha: 0.45),
          ),
        ),
        child: Icon(
          Icons.bookmark_rounded,
          color: const Color(0xFFFFD700),
          size: 13.sp,
        ),
      ),
    );
  }

  /// Continue-watching treatment: the resume bar from the home feed —
  /// play medallion, label and progress — over the followed series' art.
  Widget _buildContinueBar() {
    return Positioned(
      left: 4.w,
      right: 4.w,
      bottom: 2.5.h,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 1.1.h),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Row(
          children: [
            Container(
              width: 8.w,
              height: 8.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.accentBlue,
              ),
              child: Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 13.sp,
              ),
            ),
            SizedBox(width: 2.5.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).onbHeroContinue,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 0.5.h),
                  Container(
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: 0.62,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFD700),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 2.5.w),
            Text(
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).onbHeroEpisode7,
              style: TextStyle(
                color: const Color(0xFFFFD700),
                fontSize: 10.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Rewards treatment: a coin pill tying the medallion to the unlock
  /// economy the page describes.
  Widget _buildRewardsPill() {
    return Positioned(
      bottom: 3.h,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.h),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
          border:
              Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/coin.png',
              width: 4.5.w,
              height: 4.5.w,
              fit: BoxFit.contain,
            ),
            SizedBox(width: 2.w),
            Text(
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).onbHeroDailyCoins,
              style: TextStyle(
                color: const Color(0xFFFFD700),
                fontSize: 11.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(width: 2.w),
            Icon(
              Icons.lock_open_rounded,
              color: const Color(0xFFFFD700),
              size: 13.sp,
            ),
            SizedBox(width: 1.5.w),
            Text(
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).onbHeroUnlock,
              style: TextStyle(
                color: Colors.white,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
