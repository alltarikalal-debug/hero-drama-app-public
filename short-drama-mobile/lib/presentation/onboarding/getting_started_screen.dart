import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/typography.dart';
import 'package:sizer/sizer.dart';
import 'dart:math' as math;

import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../legal/legal_screens.dart';
import 'privacy_consent_screen.dart';

/// Getting Started Screen - First screen shown after splash
class GettingStartedScreen extends StatefulWidget {
  const GettingStartedScreen({super.key});

  @override
  State<GettingStartedScreen> createState() => _GettingStartedScreenState();
}

class _GettingStartedScreenState extends State<GettingStartedScreen>
    with TickerProviderStateMixin {
  late AnimationController _floatController;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  // Round 4: the legal spans get REAL tap recognizers (they previously
  // rendered underlined but dead). Owned here so they can be disposed.
  late final TapGestureRecognizer _termsRecognizer = TapGestureRecognizer()
    ..onTap = () {
      if (mounted) Navigator.of(context).pushNamed(LegalRoutes.terms);
    };
  late final TapGestureRecognizer _privacyRecognizer = TapGestureRecognizer()
    ..onTap = () {
      if (mounted) Navigator.of(context).pushNamed(LegalRoutes.privacy);
    };

  @override
  void initState() {
    super.initState();
    // The app's own record that this screen was built and is what the user is
    // looking at. A uiautomator dump can be stale or unreadable; a line the
    // app writes cannot, so acceptance asserts on this as well as the tree.
    debugPrint('onboarding: GettingStartedScreen built');
    _setupAnimations();
  }

  void _setupAnimations() {
    // Floating animation for decorative elements
    _floatController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    )..repeat(reverse: true);

    // Fade and slide in animation
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));

    _fadeController.forward();
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    _floatController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Main illustration area
            Expanded(
              flex: 6,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Decorative elements
                  ..._buildDecorativeElements(),

                  // The app's own mark. The photo-collage illustration this screen
                  // was generated with is not shown.
                  Image.asset(
                    'assets/images/hero_logo.png',
                    width: 62.w,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),

            // Bottom content area
            Expanded(
              flex: 4,
              child: SlideTransition(
                position: _slideAnimation,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  // A 640-high phone (360x640) leaves this block 4.8 px short
                  // of its fixed content, so the last line of the legal text
                  // was clipped. The block keeps its exact layout when it fits
                  // and scrolls when it does not.
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: constraints.maxHeight),
                        child: IntrinsicHeight(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 7.w),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Heights trimmed (2.h/7.h/2.5.h/3.h ->
                                // 1.h/6.2.h/1.6.h/1.8.h): the block's fixed
                                // content measured 26.8 px taller than its
                                // flex-4 area at 390x844, so the legal line
                                // was sliced by the bottom edge and only
                                // reachable by scrolling (V2 audit D10).
                                SizedBox(height: 1.h),

                                // Headline
                                Text(
                                  (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')))
                                      .gettingStartedHeadline,
                                  style: AppType.display(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                    height: 1.2,
                                    letterSpacing: -0.5,
                                  ),
                                ),

                                const Spacer(),

                                // Get Started button
                                _buildGetStartedButton(),

                                SizedBox(height: 1.6.h),

                                // Terms and Privacy text
                                _buildLegalText(),

                                SizedBox(height: 1.8.h),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDecorativeElements() {
    return [
      // X mark top left
      Positioned(
        top: 22.h,
        left: 10.w,
        child: AnimatedBuilder(
          animation: _floatController,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, math.sin(_floatController.value * math.pi) * 5),
              child: child,
            );
          },
          child: Text(
            '×',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w300,
              color: AppTheme.inkSoft,
            ),
          ),
        ),
      ),

      // Circle top left
      Positioned(
        top: 28.h,
        left: 6.w,
        child: AnimatedBuilder(
          animation: _floatController,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(math.cos(_floatController.value * math.pi) * 3,
                  math.sin(_floatController.value * math.pi * 0.5) * 4),
              child: child,
            );
          },
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.inkSoft, width: 1.5),
            ),
          ),
        ),
      ),

      // X mark center top
      Positioned(
        top: 18.h,
        right: 38.w,
        child: AnimatedBuilder(
          animation: _floatController,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(
                  0, math.sin(_floatController.value * math.pi * 1.5) * 4),
              child: child,
            );
          },
          child: Text(
            '×',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w300,
              color: AppTheme.inkSoft,
            ),
          ),
        ),
      ),

      // Dash top right
      Positioned(
        top: 25.h,
        right: 8.w,
        child: AnimatedBuilder(
          animation: _floatController,
          builder: (context, child) {
            return Transform.rotate(
              angle: math.pi / 4 +
                  (math.sin(_floatController.value * math.pi) * 0.1),
              child: child,
            );
          },
          child: Container(
            width: 12,
            height: 2,
            color: AppTheme.inkSoft,
          ),
        ),
      ),

      // Dash middle right
      Positioned(
        top: 40.h,
        right: 6.w,
        child: AnimatedBuilder(
          animation: _floatController,
          builder: (context, child) {
            return Transform.rotate(
              angle: -math.pi / 4 +
                  (math.cos(_floatController.value * math.pi) * 0.1),
              child: child,
            );
          },
          child: Container(
            width: 10,
            height: 2,
            color: AppTheme.inkSoft,
          ),
        ),
      ),

      // Circle bottom center
      Positioned(
        bottom: 48.h,
        left: 42.w,
        child: AnimatedBuilder(
          animation: _floatController,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(math.sin(_floatController.value * math.pi) * 3,
                  math.cos(_floatController.value * math.pi * 0.7) * 5),
              child: child,
            );
          },
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.inkSoft, width: 1.5),
            ),
          ),
        ),
      ),

      // X mark bottom
      Positioned(
        bottom: 45.h,
        right: 35.w,
        child: AnimatedBuilder(
          animation: _floatController,
          builder: (context, child) {
            return Transform.translate(
              offset:
                  Offset(0, math.sin(_floatController.value * math.pi * 2) * 3),
              child: child,
            );
          },
          child: Text(
            '×',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w300,
              color: AppTheme.inkSoft,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _buildGetStartedButton() {
    return SizedBox(
      width: double.infinity,
      height: 6.2.h,
      child: ElevatedButton(
        onPressed: () {
          // Wiring v2: '/privacy-consent' is not registered in
          // AppRoutes.routes, so the named push threw at runtime. Push the
          // screen directly instead (same replacement semantics).
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const PrivacyConsentScreen()),
          );
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.ink,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(50),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).getStarted,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
            SizedBox(width: 2.w),
            const Icon(Icons.chevron_right, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildLegalText() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        style: GoogleFonts.inter(
          fontSize: 12,
          color: const Color(0xFF666666),
          height: 1.5,
        ),
        children: [
          TextSpan(text: l10n.byContinuingYouAcceptOur),
          TextSpan(
            text: l10n.termsOfService,
            recognizer: _termsRecognizer,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppTheme.ink,
              decoration: TextDecoration.underline,
              fontWeight: FontWeight.w500,
            ),
          ),
          TextSpan(text: l10n.andAcknowledgeReceiptOfOur),
          TextSpan(
            text: l10n.privacyPolicy,
            recognizer: _privacyRecognizer,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppTheme.ink,
              decoration: TextDecoration.underline,
              fontWeight: FontWeight.w500,
            ),
          ),
          const TextSpan(text: '.'),
        ],
      ),
    );
  }
}
