// An anonymous session is not a consent record.
//
// 2026-12-09, emulator run 48254320239 on the 1.1.18 release APK, force-stop
// and relaunch on a fresh install:
//   first launch  first screen=FirstScreen.consentChain  consentRecord=false session=false
//   after kill    first screen=FirstScreen.homeByKillSwitch consentRecord=false session=true
//   after kill    navigate /home
// The app signed itself in anonymously on the relaunch ("Signing in anonymously
// with Firebase..."), that made hasSession true, and the gate read "a session
// to restore" as "consent already handled". So a viewer who kills the app
// during the consent chain reopens straight into Home, never having seen the
// privacy screen. Collection stays off without a record, which is why this is a
// first-run gate defect and not a data leak - but the chain is meant to be
// unavoidable on a device that has never answered it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/consent_gate.dart';

void main() {
  test('a fresh install with an anonymous session still sees the chain', () {
    for (final enabled in [true, false]) {
      expect(
        ConsentGate.firstScreen(
          onboardingCompleted: false,
          hasConsentRecord: false,
          onboardingEnabled: enabled,
        ),
        FirstScreen.consentChain,
        reason: 'onboardingEnabled=$enabled: a session the app created for '
            'itself is not a consent decision',
      );
    }
  });

  test('the same inputs the emulator logged now go to the chain, not Home', () {
    // The exact combination from the run: onboarding=false, consentRecord=false,
    // onboardingEnabled=false, and a session the app made itself.
    expect(
      ConsentGate.firstScreen(
        onboardingCompleted: false,
        hasConsentRecord: false,
        onboardingEnabled: false,
      ),
      isNot(FirstScreen.homeByKillSwitch),
      reason: 'this is the launch that landed on /home with no consent record',
    );
  });

  test('the gate takes no session input at all', () {
    // Not just ignored: absent. A caller cannot pass one back in by accident.
    final src = File('lib/services/consent_gate.dart').readAsStringSync();
    final shouldShow = RegExp(r'static bool shouldShowChain\(\{[^}]*\}\)')
        .firstMatch(src)!
        .group(0)!;
    expect(shouldShow.contains('hasSession'), isFalse,
        reason: 'shouldShowChain must not take a session: $shouldShow');
    final firstScreen = RegExp(r'static FirstScreen firstScreen\(\{[^}]*\}\)')
        .firstMatch(src)!
        .group(0)!;
    expect(firstScreen.contains('hasSession'), isFalse,
        reason: 'firstScreen must not take a session: $firstScreen');
  });

  test('the splash does not pass a session into the decision', () {
    final src = File('lib/presentation/splash_screen/splash_screen.dart')
        .readAsStringSync();
    final call = RegExp(r'ConsentGate\.firstScreen\(([\s\S]*?)\);')
        .firstMatch(src)!
        .group(1)!;
    expect(call.contains('hasSession'), isFalse,
        reason: 'the splash still feeds a session into the gate: $call');
  });

  test('a recorded decision still skips it, session or not', () {
    expect(
      ConsentGate.shouldShowChain(
          onboardingCompleted: false, hasConsentRecord: true),
      isFalse,
    );
    expect(
      ConsentGate.shouldShowChain(
          onboardingCompleted: true, hasConsentRecord: false),
      isFalse,
    );
  });

  test('the onboarding-exit detour keeps its own session rule', () {
    // Unchanged on purpose: that detour is about a viewer who already has a
    // session mid-flow, not about the launch gate.
    expect(
      ConsentGate.shouldDetourToConsent(
          hasConsentRecord: false, hasSession: true),
      isFalse,
    );
    expect(
      ConsentGate.shouldDetourToConsent(
          hasConsentRecord: false, hasSession: false),
      isTrue,
    );
  });
}
