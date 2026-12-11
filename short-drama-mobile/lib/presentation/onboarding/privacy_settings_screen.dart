import 'package:flutter/material.dart';
import '../../theme/typography.dart';
import 'package:sizer/sizer.dart';

import '../../core/cta_height.dart';

import '../../l10n/app_localizations.dart';
import '../../services/onboarding_service.dart';
import '../legal/legal_screens.dart';
import 'shared/onboarding_flow_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

/// Privacy Settings Screen - Detailed privacy toggle settings
/// Dark theme with toggle cards for Technical, Analytics, and Profiling
class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen>
    with SingleTickerProviderStateMixin {
  bool _analyticsEnabled = false;
  bool _profilingEnabled = false;
  bool _analyticsExpanded = false;
  bool _profilingExpanded = false;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _loadSettings();
  }

  void _setupAnimations() {
    _animController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );

    _animController.forward();
  }

  Future<void> _loadSettings() async {
    final analytics = await OnboardingService.instance.isAnalyticsEnabled();
    final profiling = await OnboardingService.instance.isProfilingEnabled();
    if (mounted) {
      setState(() {
        _analyticsEnabled = analytics;
        _profilingEnabled = profiling;
      });
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _onDenyNonEssential() async {
    await OnboardingService.instance.refuseNonEssentialPrivacy();
    await OnboardingService.instance.setOnboardingCompleted();
    if (mounted) {
      // Session-aware exit (see navigateOnboardingExit): '/login' when
      // there is no stored session and no Firebase user.
      navigateOnboardingExit(context, withSessionRoute: '/main-tabs');
    }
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

  Future<void> _onConfirm() async {
    await OnboardingService.instance.savePrivacyPreferences(
      accepted: true,
      analyticsEnabled: _analyticsEnabled,
      profilingEnabled: _profilingEnabled,
    );
    await OnboardingService.instance.setOnboardingCompleted();
    if (mounted) {
      // Session-aware exit (see navigateOnboardingExit): '/login' when
      // there is no stored session and no Firebase user.
      navigateOnboardingExit(context, withSessionRoute: '/main-tabs');
    }
  }

  void _onClose() {
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            children: [
              // Header
              _buildHeader(),

              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: 6.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 2.h),

                      // Description
                      Text(
                        l10n.privacySettingsIntro,
                        style: AppType.body(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.6,
                        ),
                      ),

                      SizedBox(height: 2.h),

                      // Privacy Policy link
                      RichText(
                        text: TextSpan(
                          style: AppType.body(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                                // Round 4: was an empty onTap — now opens
                                // the round-3 Privacy Policy screen.
                                onTap: () => Navigator.of(context)
                                    .pushNamed(LegalRoutes.privacy),
                                child: Text(
                                  l10n.privacyPolicy,
                                  style: AppType.body(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: _cw(AppTheme.rose, AppTheme.accentBlue),
                                  ),
                                ),
                              ),
                            ),
                            const TextSpan(text: '.'),
                          ],
                        ),
                      ),

                      SizedBox(height: 3.h),

                      // Technical Card (always enabled)
                      _buildTechnicalCard(),

                      SizedBox(height: 1.5.h),

                      // Analytics Card
                      _buildAnalyticsCard(),

                      SizedBox(height: 1.5.h),

                      // Profiling Card
                      _buildProfilingCard(),

                      SizedBox(height: 3.h),
                    ],
                  ),
                ),
              ),

              // Bottom buttons
              _buildBottomButtons(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.5.h),
      child: Row(
        children: [
          // Close button
          IconButton(
            onPressed: _onClose,
            icon: Icon(
              Icons.close,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: 26,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),

          SizedBox(width: 2.w),

          // Title. It takes the room between the close control and the confirm
          // circle and shrinks into it: with a Spacer on either side it had no
          // flex of its own, so at 200% text the English title overflowed the
          // row by 49 px (defect 168).
          Expanded(
            child: Text(
              l10n.privacySettingsTitle,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: AppType.body(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),

          SizedBox(width: 2.w),

          // Confirm button
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
                width: 1.5,
              ),
            ),
            child: IconButton(
              onPressed: _onConfirm,
              icon: Icon(
                Icons.check,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 22,
              ),
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTechnicalCard() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: EdgeInsets.all(4.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.privacySettingsTechnical,
                  style: AppType.body(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                SizedBox(height: 1.h),
                Text(
                  l10n.privacySettingsTechnicalDesc,
                  style: AppType.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 3.w),
          // Always-on disabled toggle
          Switch(
            value: true,
            onChanged: null, // Disabled
            activeColor: AppTheme.greyText,
            activeTrackColor: Theme.of(context).colorScheme.outlineVariant,
            inactiveThumbColor: Theme.of(context).colorScheme.onSurfaceVariant,
            inactiveTrackColor: Theme.of(context).colorScheme.outlineVariant,
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyticsCard() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(4.w),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.privacySettingsAnalytics,
                        style: AppType.body(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      SizedBox(height: 1.h),
                      Text(
                        l10n.privacySettingsAnalyticsDesc,
                        style: AppType.body(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 2.w),
                Column(
                  children: [
                    Switch(
                      value: _analyticsEnabled,
                      onChanged: (value) {
                        setState(() {
                          _analyticsEnabled = value;
                        });
                      },
                      activeColor: Theme.of(context).colorScheme.onPrimary,
                      activeTrackColor: _cw(AppTheme.success, AppTheme.accentBlue),
                      inactiveThumbColor: Theme.of(context).colorScheme.onSurfaceVariant,
                      inactiveTrackColor: AppTheme.inkMute,
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _analyticsExpanded = !_analyticsExpanded;
                        });
                      },
                      icon: AnimatedRotation(
                        turns: _analyticsExpanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          Icons.keyboard_arrow_down,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          size: 24,
                        ),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_analyticsExpanded)
            Container(
              width: double.infinity,
              padding: EdgeInsets.only(
                left: 4.w,
                right: 4.w,
                bottom: 4.w,
              ),
              child: Text(
                l10n.privacySettingsAnalyticsDetail,
                // 0xFF707070 on this card is 3.5:1 at 13px, under the 4.5:1
                // AA floor, and this is the paragraph that explains what the
                // tracker does (defect 169). greyText is 5.5:1 here and is
                // what the description above it already uses.
                style: AppType.body(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildProfilingCard() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(4.w),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.privacySettingsProfiling,
                        style: AppType.body(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      SizedBox(height: 1.h),
                      Text(
                        l10n.privacySettingsProfilingDesc,
                        style: AppType.body(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 2.w),
                Column(
                  children: [
                    Switch(
                      value: _profilingEnabled,
                      onChanged: (value) {
                        setState(() {
                          _profilingEnabled = value;
                        });
                      },
                      activeColor: Theme.of(context).colorScheme.onPrimary,
                      activeTrackColor: _cw(AppTheme.success, AppTheme.accentBlue),
                      inactiveThumbColor: Theme.of(context).colorScheme.onSurfaceVariant,
                      inactiveTrackColor: AppTheme.inkMute,
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _profilingExpanded = !_profilingExpanded;
                        });
                      },
                      icon: AnimatedRotation(
                        turns: _profilingExpanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          Icons.keyboard_arrow_down,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          size: 24,
                        ),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_profilingExpanded)
            Container(
              width: double.infinity,
              padding: EdgeInsets.only(
                left: 4.w,
                right: 4.w,
                bottom: 4.w,
              ),
              child: Text(
                l10n.privacySettingsProfilingDetail,
                style: AppType.body(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomButtons() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    // 135: 6.h is 34 px at 320x568 against a 14 px label that wraps to two
    // lines at half width, so both labels were clipped. Each button takes the
    // floor and grows when its own label needs it.
    final buttonWidth = (MediaQuery.sizeOf(context).width * 0.88 - 3.w) / 2;
    // At 320/200% the words themselves were wider than the button's content
    // box, so the labels broke mid-word - "Deny Non-Essen / tial", "Acce /
    // pt All". Wrapping cannot save a word that does not fit, so the size is
    // the largest at which every word does, measured against the same content
    // width the height is measured against.
    final labelStyle = AppType.body(
      fontSize: ctaLabelSize(
        context: context,
        labels: [
          l10n.privacySettingsDenyNonEssential,
          l10n.privacySettingsAcceptAll,
        ],
        style: AppType.body(fontSize: 14, fontWeight: FontWeight.w600),
        availableWidth: buttonWidth - 48,
      ),
      fontWeight: FontWeight.w600,
    );
    double minH(String label) => ctaMinHeight(
          context,
          fraction: 6.h,
          label: label,
          style: labelStyle,
          // Material 3's outlined button pads 24 on EACH side, so the label
          // gets buttonWidth - 48, not - 24. Measuring against the wider box
          // said one line where the label takes two, and the row came out
          // shorter than its own text (gate: 33.95 needed, 21.0 given).
          availableWidth: buttonWidth - 48,
        );
    // A two-button decision row shares one height: the taller label sets it and
    // both buttons take it. Each taking its own made Accept 47 and Deny 61 in
    // the same row (defect 167).
    final denyH = minH(l10n.privacySettingsDenyNonEssential);
    final acceptH = minH(l10n.privacySettingsAcceptAll);
    final rowH = denyH > acceptH ? denyH : acceptH;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
      decoration: const BoxDecoration(
        color: AppTheme.black,
      ),
      child: SafeArea(
        top: false,
        // IntrinsicHeight plus stretch, not a fixed height per button. rowH is
        // a hint measured from the labels, and at 200% in English it came out
        // 96 while the Deny label needed 136: a fixed height there paints the
        // label outside its own button and past the bottom of the screen.
        // ConstrainedBox(minHeight) alone lets the two buttons take different
        // heights, which is worse to look at than the overflow, so the row is
        // measured from its tallest label and both buttons take that height.
        child: IntrinsicHeight(
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Deny Non-Essential button
            Expanded(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: rowH),
                child: OutlinedButton(
                  key: const ValueKey('privacy_settings_deny'),
                  onPressed: _onDenyNonEssential,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: const Color(0xFF2A2A2A),
                    foregroundColor: Colors.white,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),
                  child: Text(l10n.privacySettingsDenyNonEssential,
                      textAlign: TextAlign.center, style: labelStyle),
                ),
              ),
            ),

            SizedBox(width: 3.w),

            // Accept All button
            Expanded(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: rowH),
                child: ElevatedButton(
                  key: const ValueKey('privacy_settings_accept'),
                  onPressed: _onAcceptAll,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.inkMute,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),
                  child: Text(l10n.privacySettingsAcceptAll,
                      textAlign: TextAlign.center, style: labelStyle),
                ),
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }
}
