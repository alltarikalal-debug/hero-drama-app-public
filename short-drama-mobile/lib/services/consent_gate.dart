/// Round 4: decides whether the explicit consent chain
/// (GettingStarted → PrivacyConsent → PrivacySettings → Login) must run.
///
/// The chain is a FIRST-launch-only gate: it shows when onboarding has not
/// completed, no consent decision has ever been recorded on this device,
/// and there is no session to restore. Anyone else — returning users,
/// users who consented through any completion path, users with a stored
/// session — skips it entirely.
///
/// Pure and side-effect free so the full matrix is unit-testable;
/// SplashScreen feeds it the three live signals.
class ConsentGate {
  const ConsentGate._();

  static bool shouldShowChain({
    required bool onboardingCompleted,
    required bool hasConsentRecord,
    required bool hasSession,
  }) =>
      !onboardingCompleted && !hasConsentRecord && !hasSession;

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
  }) =>
      !hasConsentRecord && !hasSession;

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
  static FirstScreen firstScreen({
    required bool onboardingCompleted,
    required bool hasConsentRecord,
    required bool hasSession,
    required bool onboardingEnabled,
  }) {
    if (shouldShowChain(
      onboardingCompleted: onboardingCompleted,
      hasConsentRecord: hasConsentRecord,
      hasSession: hasSession,
    )) {
      return FirstScreen.consentChain;
    }
    if (!onboardingCompleted && !onboardingEnabled) {
      return FirstScreen.homeByKillSwitch;
    }
    if (!onboardingCompleted) return FirstScreen.readyToStart;
    return FirstScreen.home;
  }
}

/// Where a launch goes next. See [ConsentGate.firstScreen].
enum FirstScreen { consentChain, homeByKillSwitch, readyToStart, home }
