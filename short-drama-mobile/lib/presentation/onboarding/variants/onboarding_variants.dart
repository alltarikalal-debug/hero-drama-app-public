import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../theme/typography.dart';
import '../../../l10n/app_localizations.dart';
import '../shared/onboarding_common_widgets.dart';
import '../shared/onboarding_flow_controller.dart';
import '../widgets/onboarding_hero_visual.dart';

// ── Onboarding 1 — original 4-page legacy flow ─────────────────────────────

class _LegacyOnboardingPageData {
  const _LegacyOnboardingPageData({
    required this.title,
    required this.description,
    required this.imageAsset,
    required this.heroType,
  });

  final String title;
  final String description;
  final String imageAsset;
  final OnboardingHeroType heroType;
}

/// Onboarding 1 — original 4-page flow with drama hero visuals.
class Onboarding1Scaffold extends StatefulWidget {
  const Onboarding1Scaffold({super.key});

  @override
  State<Onboarding1Scaffold> createState() => _Onboarding1ScaffoldState();
}

class _Onboarding1ScaffoldState extends State<Onboarding1Scaffold> {
  late final DateTime _screenOpenedAt;
  late final OnboardingFlowController _flow;
  late final PageController _pageController;
  int _currentPage = 0;

  List<_LegacyOnboardingPageData> _pages(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final appName = l10n.appTitle;
    return [
      _LegacyOnboardingPageData(
        title: l10n.onboardingWelcomeTo(appName),
        description: l10n.onboardingPageWelcomeDesc,
        imageAsset: 'assets/images/onboarding/onboarding_welcome.webp',
        heroType: OnboardingHeroType.welcome,
      ),
      // Pages 2-4 are copy, so they come from the same l10n bundle as page 1.
      // They used to be English literals in a const list, which is how a new
      // Chinese viewer swiped out of a Chinese welcome into three English
      // slides. The keys below are the ones the zh build translates.
      _LegacyOnboardingPageData(
        title: l10n.onboardingPageBiteSizedTitle,
        description: l10n.onboardingPageBiteSizedDesc,
        imageAsset: 'assets/images/onboarding/onboarding_ai_covers.webp',
        heroType: OnboardingHeroType.episode,
      ),
      _LegacyOnboardingPageData(
        title: l10n.onboardingPageNeverMissTitle,
        description: l10n.onboardingPageNeverMissDesc,
        imageAsset: 'assets/characters/pack/luna/greeting.webp',
        heroType: OnboardingHeroType.continueWatching,
      ),
      _LegacyOnboardingPageData(
        title: l10n.onboardingPageEarnTitle,
        description: l10n.onboardingPageEarnDesc,
        imageAsset: 'assets/images/coin.png',
        heroType: OnboardingHeroType.rewards,
      ),
    ];
  }

  @override
  void initState() {
    super.initState();
    _screenOpenedAt = DateTime.now();
    _pageController = PageController();
    _flow = OnboardingFlowController(
      context: context,
      screenOpenedAt: _screenOpenedAt,
    );
    _flow.preloadPaywall();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onNext() {
    final pages = _pages(context);
    if (_currentPage < pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _flow.completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = _pages(context);
    final isLastPage = _currentPage == pages.length - 1;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  onPageChanged: (i) => setState(() => _currentPage = i),
                  itemCount: pages.length,
                  itemBuilder: (context, index) =>
                      _buildPage(pages[index], index),
                ),
              ),
              // The bottom block - indicators, the primary button and on the
              // last page the legal line - is what pushed Next off the screen.
              //
              // At 320x568 and 200% the three of them are taller than the
              // space left under the pages, so the column overflowed at the
              // bottom and Next sat half off the screen with its label cut to
              // "Nex". A cap plus a scroll keeps the button reachable instead
              // of unreachable, and 45% is far above what the block needs at
              // 100% (about a fifth of this screen), so the base layout does
              // not move: nothing scrolls there.
              ConstrainedBox(
                constraints:
                    BoxConstraints(maxHeight: constraints.maxHeight * 0.45),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(6.w, 0, 6.w, 3.h),
                    child: Column(
                      children: [
                        OnboardingPageIndicators(
                          count: pages.length,
                          currentPage: _currentPage,
                        ),
                        SizedBox(height: 3.h),
                        OnboardingActionButton(
                          isLastPage: isLastPage,
                          onPressed: _onNext,
                          style: OnboardingButtonStyle.classicPill,
                        ),
                        if (isLastPage) ...[
                          SizedBox(height: 1.5.h),
                          const OnboardingLegalText(),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPage(_LegacyOnboardingPageData page, int index) {
    // A page's copy is taller than the page at 200%: it scrolls instead of
    // being cut. At 100% it fits, so nothing moves and nothing scrolls.
    return SingleChildScrollView(
      child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 6.w),
      child: Column(
        children: [
          SizedBox(height: 2.h),
          OnboardingHeroVisual(
            key: ValueKey(index),
            type: page.heroType,
            imageAsset: page.imageAsset,
            pageKey: index,
          ),
          SizedBox(height: 3.h),
          if (index == 0) ...[
            Text(
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).onboardingWelcomeToLabel,
              style: GoogleFonts.inter(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
                letterSpacing: 0.3,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 0.8.h),
            Text(
              AppLocalizations.of(context)?.appTitle ?? 'HERO DRAMA',
              style: AppType.display(
                fontSize: 24.sp,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
                letterSpacing: -0.3,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
            ),
          ] else ...[
            Text(
              page.title,
              style: GoogleFonts.inter(
                fontSize: 24.sp,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
                letterSpacing: -0.3,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          SizedBox(height: 1.5.h),
          Text(
            page.description,
            style: GoogleFonts.inter(
              fontSize: 14.sp,
              fontWeight: FontWeight.w400,
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      ),
    );
  }
}
