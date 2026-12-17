import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../theme/typography.dart';
import 'package:sizer/sizer.dart';

import '../../core/cta_height.dart';

import '../../l10n/app_localizations.dart';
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
  /// The smallest the logo gets when a large text scale takes its height.
  static const double _logoFloor = 64;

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
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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
          // The way forward is pinned. The pill and the legal line keep their
          // own space at the bottom of the viewport and the headline takes what
          // is left, scrolling inside it when a large text scale makes it
          // taller than the space. Before this, the whole block sat in one
          // scroll view: at 2.0x on 360x800 the pill measured 885.5..952.5 and
          // the legal line 960.5..1014.5 against an 800 px viewport, so the one
          // screen whose only job is to get someone moving opened with no
          // visible button. The text scale is not capped and the pill is not
          // shrunk to buy the room.
          return Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, area) {
                    final l10n = (AppLocalizations.of(context) ??
                        lookupAppLocalizations(const Locale('en')));
                    final headlineStyle = AppType.display(
                      fontSize: headlineSize,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                      height: 1.2,
                      letterSpacing: -0.5,
                    );
                    final topGap = short ? 0.5.h : 1.h;
                    final textWidth = area.maxWidth - 2 * 7.w;
                    final painter = TextPainter(
                      text: TextSpan(
                          text: l10n.gettingStartedHeadline,
                          style: headlineStyle),
                      textDirection: Directionality.of(context),
                      textScaler: MediaQuery.textScalerOf(context),
                    )..layout(maxWidth: textWidth);
                    // The headline measured at its real scale, with its gaps.
                    final headlineBlock = topGap + painter.height + 12;
                    // The logo is the elastic element: it takes what the
                    // headline leaves, never less than [_logoFloor]. Only when
                    // even the floor leaves the headline overflowing does the
                    // headline scroll, with a fade that appears only then.
                    final room = area.maxHeight - headlineBlock;
                    final logoHeight = room >= _logoFloor
                        ? room
                        : _logoFloor.clamp(0.0, area.maxHeight);
                    final headlineHeight = area.maxHeight - logoHeight;
                    final overflows = headlineBlock > headlineHeight + 0.5;
                    Widget headline = Padding(
                      padding: EdgeInsets.symmetric(horizontal: 7.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(height: topGap),
                          Text(l10n.gettingStartedHeadline,
                              style: headlineStyle),
                          const SizedBox(height: 12),
                        ],
                      ),
                    );
                    if (overflows) {
                      headline = ShaderMask(
                        shaderCallback: (r) => const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.white, Colors.white, Colors.transparent],
                          stops: [0.0, 0.85, 1.0],
                        ).createShader(r),
                        blendMode: BlendMode.dstIn,
                        child: SingleChildScrollView(child: headline),
                      );
                    }
                    return Column(
                      children: [
                        SizedBox(
                          height: logoHeight,
                          child: Center(
                            // The app's own mark. The photo-collage
                            // illustration this screen was generated with is
                            // not shown.
                            child: Image.asset(
                              'assets/images/hero_logo.png',
                              width: 62.w,
                              height: logoHeight,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: headlineHeight,
                          child: SlideTransition(
                            position: _slideAnimation,
                            child: FadeTransition(
                              opacity: _fadeAnimation,
                              child: headline,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // Pinned to the bottom of the viewport at every text scale.
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 7.w),
                child: Column(
                  children: [
                    _buildGetStartedButton(),
                    const SizedBox(height: 8),
                    _buildLegalText(),
                    const SizedBox(height: 9),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }


  Widget _buildGetStartedButton() {
    final cs = Theme.of(context).colorScheme;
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
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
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
    final cs = Theme.of(context).colorScheme;
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        // A RichText inherits no DefaultTextStyle, so every style here has to
        // carry the chain itself.
        style: AppType.body(
          fontSize: 12,
          color: cs.onSurfaceVariant,
          height: 1.5,
        ),
        children: [
          TextSpan(text: l10n.byContinuingYouAcceptOur),
          TextSpan(
            text: l10n.termsOfService,
            recognizer: _termsRecognizer,
            style: AppType.body(
              fontSize: 12,
              color: cs.onSurface,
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
              color: cs.onSurface,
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
