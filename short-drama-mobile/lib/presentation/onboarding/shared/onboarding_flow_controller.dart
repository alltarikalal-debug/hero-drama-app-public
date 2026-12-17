import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../services/firebase/remote_config_service.dart';
import '../../../services/auth/auth_service.dart';
import '../../../services/marketing/marketing_analytics_service.dart';
import '../../../services/marketing/marketing_funnel_events.dart';
import '../../../services/onesignal_service.dart';
import '../../../services/consent_gate.dart';
import '../../../services/onboarding_service.dart';
import '../privacy_consent_screen.dart';
import '../../../services/paywall_preload_service.dart';
import '../../../services/rating_service.dart';

/// Session-aware exit navigation for every onboarding completion path
/// (flow controller + privacy consent/settings screens).
///
/// Wiring v2 GAP-FIXED: onboarding completion used to navigate straight to
/// Home assuming a session exists, but bootstrap no longer auto-creates a
/// guest session on fresh installs and splash gates returning launches on a
/// restored session (else '/login'). A first-run user therefore landed on
/// Home session-less. Now: with a stored session (TokenStore refresh token,
/// via [AuthService.hasStoredSession]) OR a live Firebase user, go to
/// [withSessionRoute] as before; with neither, go to '/login'. Every auth
/// probe is guarded — any failure is treated as "no session".
void navigateOnboardingExit(
  BuildContext context, {
  required String withSessionRoute,
}) {
  var hasSession = false;
  try {
    // AuthService binds FirebaseAuth lazily, so this read only touches
    // TokenStore and works before (or without) Firebase initialisation.
    hasSession = AuthService.instance.hasStoredSession;
  } catch (_) {
    hasSession = false;
  }
  if (!hasSession) {
    try {
      hasSession = FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      hasSession = false;
    }
  }
  if (!context.mounted) return;
  if (!hasSession && RemoteConfigService.instance.isMockMode) {
    // Offline library mode: there is no server, so parking the user at a
    // login wall would show him an empty app. Open the bundled catalogue
    // instead; Profile still offers sign-in. Consent screens are unaffected
    // (they are separate steps before this exit).
    () async {
      var ok = false;
      try {
        ok = await AuthService.instance.signInOffline();
      } catch (_) {}
      if (!context.mounted) return;
      Navigator.pushReplacementNamed(
        context,
        ok ? withSessionRoute : '/login',
      );
    }();
    return;
  }
  Navigator.pushReplacementNamed(
    context,
    hasSession ? withSessionRoute : '/login',
  );
}

/// Shared completion flow for all onboarding variants.
class OnboardingFlowController {
  OnboardingFlowController({
    required this.context,
    required this.screenOpenedAt,
  });

  final BuildContext context;
  final DateTime screenOpenedAt;

  void preloadPaywall() {
    PaywallPreloadService.instance.preload();
  }

  Future<void> completeOnboarding() async {
    // R6-H4 (F11): completing onboarding is NOT a consent decision. This
    // method used to call acceptAllPrivacy() unconditionally, so a user
    // routed through the variants (splash → '/ready-to-start') granted
    // full tracking consent merely by paging through onboarding — and a
    // previously stored Refuse was silently overwritten. Now:
    //  • no recorded decision → detour to the explicit consent screen
    //    (Accept All / Refuse / Customize are all offered there); it
    //    stamps the consent record and exits the flow itself, exactly
    //    like the GettingStarted → PrivacyConsent chain;
    //  • a recorded decision → honoured verbatim, never re-written here,
    //    and analytics collection follows the stored choice.
    final onboarding = OnboardingService.instance;
    final record = await onboarding.consentRecord();
    // The consent screen has one owner: the splash's entry decision. This used
    // to be a second, independent push, keyed only on "no record" - so a
    // viewer who signed in during onboarding, and therefore had a session the
    // app had already accepted, was pushed back to consent. The rule now lives
    // in ConsentGate with the rest of it.
    var hasSession = false;
    try {
      hasSession = AuthService.instance.hasStoredSession;
    } catch (_) {
      hasSession = false;
    }
    if (ConsentGate.shouldDetourToConsent(
      hasConsentRecord: record != null,
      hasSession: hasSession,
    )) {
      if (context.mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const PrivacyConsentScreen()),
        );
      }
      return;
    }
    await onboarding.setOnboardingCompleted();
    await OneSignalService.optInAfterOnboarding();
    // A session with no consent record reaches here, and that is deliberate:
    // there is no decision to honour, so collection stays off - never on by
    // default, which is what the C1/F11 rule forbids.
    await MarketingAnalyticsService.instance
        .setCollectionEnabled(record?.analyticsEnabled ?? false);
    await MarketingFunnelEvents.trackOnboardingStarted();
    final durationMs = DateTime.now().difference(screenOpenedAt).inMilliseconds;
    await MarketingFunnelEvents.trackOnboardingCompleted(
        durationMs: durationMs);
    await RatingService().markPendingReviewAfterOnboarding();
    if (context.mounted) {
      navigateOnboardingExit(context, withSessionRoute: '/home');
    }
  }
}
