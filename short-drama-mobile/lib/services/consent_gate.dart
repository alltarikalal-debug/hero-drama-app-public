import '../qa/qa_boot.dart';

/// Round 4: decides whether the explicit consent chain
/// (GettingStarted → PrivacyConsent → PrivacySettings → Login) must run.
///
/// The chain is a FIRST-launch-only gate: it shows when onboarding has not
/// completed and no consent decision has ever been recorded on this device.
/// Returning users, and users who consented through any completion path, skip
/// it entirely.
///
/// A stored session is deliberately NOT an input (2026-12-09). The app signs
/// itself in anonymously on a launch where nothing else answered, so a session
/// exists on the second launch of a device that has never consented. Counting
/// that as "a session to restore" let a kill-and-reopen during the chain land
/// on Home with consentRecord=false and the privacy screen never shown
/// (emulator run 48254320239: first launch consentChain, relaunch
/// homeByKillSwitch, both with consentRecord=false). Collection is unaffected:
/// with no record it stays off, as it always did.
///
/// Pure and side-effect free so the full matrix is unit-testable;
/// SplashScreen feeds it the two live signals.
///
/// It is also the one place the QA boot switches are applied to the launch
/// decision, so a gate added to the first-run chain later cannot re-enter a QA
/// boot without going through [firstScreen] first. The defines themselves are
/// read once, in [QaBoot].
class ConsentGate {
  const ConsentGate._();

  /// QA ONLY (`--dart-define=QA_SKIP_CONSENT=true`): a QA dispatch declares the
  /// consent screen already answered, because the emulator harness cannot
  /// answer it. False in every build that does not pass the define, which is
  /// every real build and every store build; `test/qa_skip_consent_test.dart`
  /// holds that line, because a bypass that can drift on is worse than a night
  /// of failed taps.
  static bool get qaSkipConsent => QaBoot.skipConsent;

  static bool shouldShowChain({
    required bool onboardingCompleted,
    required bool hasConsentRecord,
    bool? qaSkip,
  }) {
    if (qaSkip ?? QaBoot.skipConsent) return false;
    return !onboardingCompleted && !hasConsentRecord;
  }

  /// Whether finishing onboarding must detour to the consent screen.
  ///
  /// The entry gate above owns the consent decision. Once the app has accepted
  /// a session, the consent screen is never pushed again: that detour is what
  /// produced the reported loop - preview sign-in returned 200, discover
  /// loaded, and the viewer was then parked on a consent screen that already
  /// knew they had a session. A stored session with no consent record keeps
  /// collection off and continues; it does not go back through the chain.
  static bool shouldDetourToConsent({
    required bool hasConsentRecord,
    required bool hasSession,
    bool? qaSkip,
  }) {
    if (qaSkip ?? QaBoot.skipConsent) return false;
    return !hasConsentRecord && !hasSession;
  }

  /// The screen a launch goes to, as one decision instead of a chain of ifs in
  /// the splash.
  ///
  /// The consent chain comes FIRST, ahead of the onboarding kill-switch: the
  /// switch is a remote flag, and on 2026-12-05 the acceptance emulator
  /// resolved `show_ready_to_start` to false and every fresh install went
  /// straight to Home with no consent chain at all (route inputs logged:
  /// onboarding=false onboardingEnabled=false rcInitialized=true). A remote
  /// flag may skip onboarding copy; it may not skip a viewer's consent, which
  /// nothing else on that path ever asks for.
  ///
  /// QA boots come before all of it: a build that names the screen it wants
  /// goes straight to the shell. Six emulator runs on 2026-12-08 were spent on
  /// the consent screen and then the five-page carousel before this existed.
  /// The optional arguments exist so the whole matrix, QA branches included, is
  /// testable without passing dart-defines to the test runner.
  static FirstScreen firstScreen({
    required bool onboardingCompleted,
    required bool hasConsentRecord,
    required bool onboardingEnabled,
    bool? qaSkipConsent,
    bool? qaSkipOnboarding,
    bool? qaStraightToShell,
  }) {
    if (qaStraightToShell ?? QaBoot.straightToShell) return FirstScreen.home;
    final skipOnboarding = qaSkipOnboarding ?? QaBoot.skipOnboarding;
    final onboarded = onboardingCompleted || skipOnboarding;
    if (shouldShowChain(
      onboardingCompleted: onboarded,
      hasConsentRecord: hasConsentRecord,
      qaSkip: qaSkipConsent,
    )) {
      return FirstScreen.consentChain;
    }
    if (!onboarded && !onboardingEnabled) {
      return FirstScreen.homeByKillSwitch;
    }
    if (!onboarded) return FirstScreen.readyToStart;
    return FirstScreen.home;
  }
}

/// Where a launch goes next. See [ConsentGate.firstScreen].
enum FirstScreen { consentChain, homeByKillSwitch, readyToStart, home }
