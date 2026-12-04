import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/typography.dart';
import 'package:sizer/sizer.dart';

import '../../l10n/app_localizations.dart';
import '../../services/onboarding_service.dart';
import '../legal/legal_screens.dart';
import 'privacy_settings_screen.dart';
import 'shared/onboarding_flow_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

/// Privacy Consent Screen - "Customize your experience"
/// Dark theme with Accept All, Refuse, and Customize Preferences options
class PrivacyConsentScreen extends StatefulWidget {
  const PrivacyConsentScreen({super.key});

  @override
  State<PrivacyConsentScreen> createState() => _PrivacyConsentScreenState();
}

class _PrivacyConsentScreenState extends State<PrivacyConsentScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
  }

  void _setupAnimations() {
    _animController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _onAcceptAll() async {
    await OnboardingService.instance.acceptAllPrivacy();
    await OnboardingService.instance.setOnboardingCompleted();
    if (mounted) {
      // Session-aware exit (see navigateOnboardingExit): '/login' when
      // there is no stored session and no Firebase user.
      navigateOnboardingExit(context, withSessionRoute: '/main-tabs');
    }
  }

  Future<void> _onRefuse() async {
    await OnboardingService.instance.refuseNonEssentialPrivacy();
    await OnboardingService.instance.setOnboardingCompleted();
    if (mounted) {
      navigateOnboardingExit(context, withSessionRoute: '/main-tabs');
    }
  }

  void _onCustomizePreferences() {
    // Wiring v2: '/privacy-settings' is not registered in
    // AppRoutes.routes, so the named push threw at runtime. Push the
    // screen directly instead.
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PrivacySettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Scaffold(
      backgroundColor: AppTheme.black,
      body: SafeArea(
        child: SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Column(
              children: [
                // Scrollable content area
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: 6.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: 4.h),

                        // Welcome header
                        Row(
                          children: [
                            Text(
                              (AppLocalizations.of(context) ??
                                      lookupAppLocalizations(
                                          const Locale('en')))
                                  .welcomeToHeroDrama,
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                                color: const Color(0xFFE0E0E0),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text('👋', style: TextStyle(fontSize: 16)),
                          ],
                        ),

                        SizedBox(height: 1.5.h),

                        // Main title
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                l10n.customizeYourExperience,
                                style: AppType.display(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text('🤗', style: TextStyle(fontSize: 28)),
                          ],
                        ),

                        SizedBox(height: 4.h),

                        // Description text
                        Text(
                          l10n.privacyConsentDescription,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: AppTheme.silverText,
                            height: 1.6,
                          ),
                        ),

                        SizedBox(height: 3.h),

                        Text(
                          l10n.privacyConsentAlternative,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: AppTheme.silverText,
                            height: 1.6,
                          ),
                        ),

                        SizedBox(height: 3.h),

                        // Privacy Policy link
                        RichText(
                          text: TextSpan(
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                              color: AppTheme.silverText,
                              height: 1.6,
                            ),
                            children: [
                              TextSpan(
                                text: l10n.forMoreInformationAboutHowWeProcess,
                              ),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.baseline,
                                baseline: TextBaseline.alphabetic,
                                child: GestureDetector(
                                  // Round 4: was an empty onTap — now
                                  // opens the round-3 Privacy Policy screen.
                                  onTap: () => Navigator.of(context)
                                      .pushNamed(LegalRoutes.privacy),
                                  child: Text(
                                    l10n.privacyPolicy,
                                    style: GoogleFonts.inter(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: _cw(AppTheme.rose, AppTheme.accentBlue),
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ),
                              ),
                              const TextSpan(text: '.'),
                            ],
                          ),
                        ),

                        SizedBox(height: 3.h),
                      ],
                    ),
                  ),
                ),

                // Fixed bottom buttons area
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6.w),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Accept All and Continue button
                      _buildAcceptButton(),

                      SizedBox(height: 1.5.h),

                      // Refuse button
                      _buildRefuseButton(),

                      SizedBox(height: 1.5.h),

                      // Customize Preferences link
                      TextButton(
                        onPressed: _onCustomizePreferences,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.symmetric(
                            horizontal: 4.w,
                            vertical: 1.h,
                          ),
                        ),
                        child: Text(
                          l10n.customizePreferences,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.silverText,
                            decoration: TextDecoration.underline,
                            decorationColor: AppTheme.silverText,
                          ),
                        ),
                      ),

                      SizedBox(height: 2.h),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAcceptButton() {
    return SizedBox(
      width: double.infinity,
      height: 7.h,
      child: ElevatedButton(
        onPressed: _onAcceptAll,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFFFF8E7),
          foregroundColor: AppTheme.ink,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(50),
          ),
        ),
        child: Text(
          (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).acceptAllAndContinue,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }

  Widget _buildRefuseButton() {
    return SizedBox(
      width: double.infinity,
      height: 7.h,
      child: OutlinedButton(
        onPressed: _onRefuse,
        style: OutlinedButton.styleFrom(
          // Visually secondary by design (V2 audit D12): Accept is the
          // filled cream pill; Refuse must not be its twin. Transparent
          // fill, light text, and a real outline keep it one clear step
          // below the primary action.
          backgroundColor: Colors.transparent,
          foregroundColor: const Color(0xFFE0E0E0),
          side: const BorderSide(color: Color(0xFF8A8A8A), width: 1.2),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(50),
          ),
        ),
        child: Text(
          (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).refuse,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}
