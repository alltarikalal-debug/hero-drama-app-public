import 'package:flutter/material.dart';

import '../../widgets/back_control.dart';

import '../../theme/typography.dart';
import 'package:sizer/sizer.dart';

import '../../l10n/app_localizations.dart';
import '../../services/onboarding_service.dart';
import '../../core/cta_height.dart';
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

  /// Body type size. One size for the whole legal body, so every line in the
  /// scroll area sits on one grid.
  static const double _bodyFontSize = 15;

  /// Line pitches, largest first. The body takes the largest pitch whose line
  /// grid still holds the whole description above the buttons, so the sentence
  /// that says what Accept does is never the line that gets cut.
  static const List<double> _bodyPitches = <double>[1.6, 1.5, 1.45, 1.4, 1.35];

  /// The body follows the app theme, so this screen is dark in the default
  /// theme and light under Light mode, like every other screen. It used to paint
  /// AppTheme.silverText on AppTheme.black regardless of the theme.
  TextStyle _bodyStyle(double pitch) => AppType.body(
        fontSize: _bodyFontSize,
        fontWeight: FontWeight.w400,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        height: pitch,
      );

  static double _measuredHeight(String text, TextStyle style, double width) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    return painter.height;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en')));
    // At large text the three choices no longer fit under the body: the column
    // overflowed and Refuse and Customize sat below the fold with nothing on
    // the screen able to scroll them into reach. Above 1.5 the whole screen
    // scrolls as one block - heading, body, choices - so every choice can be
    // brought into view and tapped.
    final bigText = MediaQuery.textScalerOf(context).scale(1.0) > 1.5;
    // Short viewports, not just large text. At 320 wide the header and the
    // three choices take about 345 dp, so the body keeps three or more lines
    // only above roughly 480 dp of height. Below that the fixed layout gave it
    // one line and the bottom fade dimmed that line to near-invisible - on a
    // frame from run 50199926431, a 213x427 logical viewport, the whole
    // consent paragraph read "We use tracking" at about 20% opacity, which is
    // the paragraph the viewer is being asked to consent to. The screen
    // scrolls as one instead, the same layout large text already uses, so
    // every line is readable at full opacity.
    final shortViewport = MediaQuery.sizeOf(context).height < 480;
    final header = Padding(
      padding: EdgeInsets.fromLTRB(6.w, 4.h, 6.w, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A way back when this screen was pushed, nothing when it
          // is the first screen of first-run.
          const BackControl(),

          Text(
            l10n.welcomeToHeroDrama,
            style: AppType.body(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: 1.5.h),
          Text(
            l10n.customizeYourExperience,
            style: AppType.display(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
              height: 1.2,
            ),
          ),
          SizedBox(height: 4.h),
        ],
      ),
    );
    final choices = Padding(
      padding: EdgeInsets.symmetric(horizontal: 6.w),
      child: _choices(l10n),
    );
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: (bigText || shortViewport)
                ? LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      child: Column(
                        children: [
                          header,
                          // Inside the scroll view maxHeight is infinite, so
                          // the body is handed the height the screen has.
                          _legalBody(l10n,
                              maxHeight: box.maxHeight, wholeBody: true),
                          choices,
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      header,
                      Expanded(child: _legalBody(l10n)),
                      choices,
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  /// The legal body, in one text block on one line grid.
  ///
  /// The viewport height is a whole number of body lines, so its resting
  /// bottom edge always falls between two lines at any width: a half-drawn
  /// line is impossible by construction, not by tuning a number for one
  /// screen. The pitch is chosen by measurement so the description - including
  /// its last sentence, "Accept All and Continue." - is wholly above the
  /// buttons at rest; the alternative paragraph and the policy link share the
  /// same grid and scroll, with a fade at the bottom edge that says they do.
  ///
  /// [maxHeight] bounds the maths when the caller already knows the height it
  /// has, because inside a scroll view `box.maxHeight` is infinite. [wholeBody]
  /// is the large-text case: the page scrolls as one, so the body is laid out
  /// at its own height instead of inside a viewport. Nothing is cut there, so
  /// there is nothing to fit and no fade to draw.
  Widget _legalBody(AppLocalizations l10n,
      {double? maxHeight, bool wholeBody = false}) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - 12.w;
        final bound = maxHeight ?? box.maxHeight;
        if (width <= 0 || bound <= 0) return const SizedBox.shrink();

        final body = _bodyText(l10n, width);

        if (wholeBody) {
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: 6.w),
            child: Align(
              alignment: Alignment.topCenter,
              child: body(_bodyStyle(_bodyPitches.first)),
            ),
          );
        }

        double pitch = _bodyPitches.last;
        double viewport = 0;
        for (final candidate in _bodyPitches) {
          final line = _bodyFontSize * candidate;
          final grid = (bound / line).floor() * line;
          if (_measuredHeight(
                  l10n.privacyConsentDescription, _bodyStyle(candidate), width) <=
              grid) {
            pitch = candidate;
            viewport = grid;
            break;
          }
        }
        final style = _bodyStyle(pitch);
        final line = _bodyFontSize * pitch;
        if (viewport <= 0) {
          // Shorter than the smallest pitch can hold: the body scrolls, and
          // the grid still stops the cut from landing mid-line.
          viewport = (bound / line).floor() * line;
          if (viewport <= 0) viewport = bound;
        }

        final scrolls = _measuredHeight(
              '${l10n.privacyConsentDescription}\n\n'
              '${l10n.privacyConsentAlternative}\n\n'
              '${l10n.forMoreInformationAboutHowWeProcess}'
              '${l10n.privacyPolicy}.',
              style,
              width,
            ) >
            viewport + 0.5;

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: 6.w),
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: viewport,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: SingleChildScrollView(child: body(style)),
                  ),
                  if (scrolls)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 28,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                Theme.of(context)
                                    .scaffoldBackgroundColor
                                    .withValues(alpha: 0),
                                Theme.of(context).scaffoldBackgroundColor,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// The legal body at [width], built once and styled by the caller so the
  /// pitch can be chosen after the text is measured.
  Widget Function(TextStyle style) _bodyText(
      AppLocalizations l10n, double width) {
    return (TextStyle style) => Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(
                  text: '${l10n.privacyConsentDescription}\n\n'
                      '${l10n.privacyConsentAlternative}\n\n'),
              TextSpan(text: l10n.forMoreInformationAboutHowWeProcess),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: GestureDetector(
                  onTap: () =>
                      Navigator.of(context).pushNamed(LegalRoutes.privacy),
                  child: Text(
                    l10n.privacyPolicy,
                    style: style.copyWith(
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
          style: style,
        );
  }

  Widget _choices(AppLocalizations l10n) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Two equal choices, one above the other, and a third
        // of the same height below them. Accept is not the
        // filled one and Refuse is not the quiet one.
        //
        // The V2 audit (D12) said the opposite - that Refuse
        // must not be Accept's twin - and it was right about the
        // risk and wrong about the cause. Refuse used to write
        // analytics=false and profiling=false while every AdMob
        // request was built with a bare AdRequest(), so a viewer
        // who refused still got personalised ads: the twin would
        // have been a lie. Since Dec 5 2026 the refusal is real
        // (AdConsent reads the stored record for every ad
        // request), so equal weight is now honest, and a screen
        // that leans on one answer before the viewer has read
        // anything is not a choice.
        _choiceButton(
          key: const ValueKey('consent_accept'),
          label: l10n.acceptAllAndContinue,
          onPressed: _onAcceptAll,
        ),
        SizedBox(height: 1.5.h),
        _choiceButton(
          key: const ValueKey('consent_refuse'),
          label: l10n.refuse,
          onPressed: _onRefuse,
        ),
        SizedBox(height: 1.5.h),
        _choiceButton(
          key: const ValueKey('consent_customize'),
          label: l10n.customizePreferences,
          onPressed: _onCustomizePreferences,
          outlined: true,
        ),
        SizedBox(height: 2.h),
      ],
    );
  }

  /// One shape for every choice on this screen: same width, same height,
  /// same radius, same type. [outlined] is the third option, which sits
  /// below the two answers; the two answers themselves are built the same
  /// way so neither reads as the recommended one.
  Widget _choiceButton({
    required Key key,
    required String label,
    required VoidCallback onPressed,
    bool outlined = false,
  }) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(50));
    final style = AppType.body(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
    );
    final text = Text(label, style: style);
    // 134: 7.h is 40 px at 320x568 against a 23 px label plus the button's
    // padding, so the label was sliced. The fraction stays as the floor; the
    // label decides when it needs more.
    return SizedBox(
      key: key,
      width: double.infinity,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: ctaMinHeight(
            context,
            fraction: 7.h,
            label: label,
            style: style,
            horizontalPadding: 12.w,
          ),
        ),
        child: outlined
          ? OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                side: BorderSide(
                    color: Theme.of(context).colorScheme.outline, width: 1.2),
                elevation: 0,
                shape: shape,
              ),
              child: text,
            )
          : ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                elevation: 0,
                shape: shape,
              ),
              child: text,
            ),
      ),
    );
  }
}
