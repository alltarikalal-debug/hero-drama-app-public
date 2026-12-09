import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/typography.dart';
import 'package:sizer/sizer.dart';

import '../../core/cta_height.dart';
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
        child: LayoutBuilder(builder: (context, viewport) {
          // Item 138: after the CTA sizing fix the button is 51 px instead of
          // 35 px, and on a 568-high phone the fixed content outgrew its flex-4
          // area, so the legal line sat cut at the fold until the viewer
          // scrolled. A short screen gives the copy more of the height and the
          // mark less, which is the right trade on the first screen a new
          // viewer sees: the logo is a mark, the legal line is not optional.
          final short = viewport.maxHeight < 620;
          // Three sizes, because the copy has to fit a 568-high phone without
          // scrolling and still read as a headline on a 733-high one. The flex
          // split only changes on the shortest screens; a 640-high phone keeps
          // the design's proportions and takes a slightly smaller headline.
          final headlineSize =
              viewport.maxHeight < 620 ? 24.0 : (viewport.maxHeight < 700 ? 28.0 : 32.0);
          return Column(
          children: [
            // Main illustration area
            Expanded(
              flex: short ? 4 : 6,
              // The art area's height, because the decorative marks are held
              // inside it and its height is not the screen's: the same offset in
              // `.h` lands inside on a 640-high phone and outside on a 568-high
              // one. See _hold.
              child: LayoutBuilder(
                builder: (context, artBox) => Stack(
                  alignment: Alignment.center,
                  children: [
                    // Decorative elements
                    ..._buildDecorativeElements(context, artBox.maxHeight),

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
            ),

            // Bottom content area
            Expanded(
              flex: short ? 6 : 4,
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
                                SizedBox(height: short ? 0.5.h : 1.h),

                                // Headline
                                Text(
                                  (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')))
                                      .gettingStartedHeadline,
                                  style: AppType.display(
                                    fontSize: headlineSize,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                    height: 1.2,
                                    letterSpacing: -0.5,
                                  ),
                                ),

                                const Spacer(),

                                // 133: at 320x568 en the four-line headline
                                // left the Spacer at 0 and abutted the button.
                                // 12 px is the floor; on a taller screen the
                                // Spacer still takes the rest.
                                const SizedBox(height: 12),

                                // Get Started button
                                _buildGetStartedButton(),

                                // Whole pixels, not 1.6.h and 1.8.h: those are
                                // 9.088 and 10.224 at 320x568, and the block's
                                // total landed 0.75 dp taller than its
                                // viewport, so a scrollable existed at 100% in
                                // both languages. The gaps are decoration; the
                                // block's height has to be able to fit.
                                const SizedBox(height: 8),

                                // Terms and Privacy text
                                _buildLegalText(),

                                const SizedBox(height: 9),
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
          );
        }),
      ),
    );
  }

  /// Room a mark keeps from the art area's edge.
  ///
  /// The float animates each mark by up to 5 dp and the dash also rotates, so a
  /// mark held flush to the edge would still paint past it.
  static const double _markPad = 6;

  /// The style a mark paints in. Kept in one place because the height is
  /// measured with it: a mark measured in a different style is measured wrong.
  TextStyle _markStyle(double fontSize) => GoogleFonts.inter(
        fontSize: fontSize,
        fontWeight: FontWeight.w300,
        color: AppTheme.inkSoft,
      );

  /// How tall a mark's glyph is when it paints, at the reader's text scale and
  /// under the ambient DefaultTextStyle it merges into.
  double _markHeight(BuildContext context, double fontSize) {
    final painter = TextPainter(
      text: TextSpan(
          text: '×',
          style: DefaultTextStyle.of(context).style.merge(_markStyle(fontSize))),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    return painter.height;
  }

  /// Holds a mark inside the art area, measured from either edge.
  ///
  /// The marks are offset in `.h`, a fraction of the screen, but they live in
  /// the art area, which is not the screen: 227.2 dp tall on 320x568 against
  /// 384.0 on 320x640. Three of them are inside on 640 and outside on 568, where
  /// the Stack clips them: the bottom × at y=-48.4, the circle at -51.4, and the
  /// dash landing exactly on the bottom edge. Holding the offset against the
  /// area's own height keeps them whole on 568 and leaves 640 exactly where it
  /// already was, because there the clamp never bites.
  double _hold(double offset, double markHeight, double artHeight) => offset
      .clamp(_markPad, math.max(_markPad, artHeight - markHeight - _markPad))
      .toDouble();

  List<Widget> _buildDecorativeElements(BuildContext context, double artHeight) {
    return [
      // X mark top left
      Positioned(
        top: _hold(22.h, _markHeight(context, 20), artHeight),
        left: 10.w,
        child: AnimatedBuilder(
          animation: _floatController,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, math.sin(_floatController.value * math.pi) * 5),
              child: child,
            );
          },
          child: Text('×', style: _markStyle(20)),
        ),
      ),

      // Circle top left
      Positioned(
        top: _hold(28.h, 8, artHeight),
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
        top: _hold(18.h, _markHeight(context, 16), artHeight),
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
          child: Text('×', style: _markStyle(16)),
        ),
      ),

      // Dash middle right
      Positioned(
        top: _hold(40.h, 2, artHeight),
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
        bottom: _hold(48.h, 6, artHeight),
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
        bottom: _hold(45.h, _markHeight(context, 14), artHeight),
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
          child: Text('×', style: _markStyle(14)),
        ),
      ),
    ];
  }

  Widget _buildGetStartedButton() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    // AppType, not a bare GoogleFonts.inter: google_fonts answers with a
    // fontFamilyFallback of just that family, and a non-null fallback on a
    // style replaces the inherited chain on merge. A zh label drawn through a
    // bare style is notdef boxes on the first screen a new viewer sees.
    final labelStyle = AppType.body(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.3,
    );
    // 133: 6.2.h is 35 px at 320x568 against a 16 px label and a 22 px
    // chevron plus the button's padding, so both were sliced. The fraction is
    // the floor; the taller of label and chevron decides when it needs more.
    return SizedBox(
      width: double.infinity,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: ctaMinHeight(
            context,
            fraction: 6.2.h,
            label: l10n.getStarted,
            style: labelStyle,
            iconHeight: 22,
            horizontalPadding: 14.w,
          ),
        ),
        child: ElevatedButton(
        key: const ValueKey('get_started'),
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
            Text(l10n.getStarted, style: labelStyle),
            SizedBox(width: 2.w),
            const Icon(Icons.chevron_right, size: 22),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildLegalText() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        // A RichText inherits no DefaultTextStyle, so every style here has to
        // carry the chain itself.
        style: AppType.body(
          fontSize: 12,
          color: const Color(0xFF666666),
          height: 1.5,
        ),
        children: [
          TextSpan(text: l10n.byContinuingYouAcceptOur),
          TextSpan(
            text: l10n.termsOfService,
            recognizer: _termsRecognizer,
            style: AppType.body(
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
            style: AppType.body(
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
