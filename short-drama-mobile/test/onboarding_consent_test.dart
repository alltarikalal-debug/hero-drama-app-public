// INST-10 Wave 1, batch 3: Onboarding.
//
// The first-launch consent chain is a gate, not a page: it may only run for a
// device that has never finished onboarding, has never recorded a consent
// decision, and has no session to restore. Getting that wrong in either
// direction is user-visible - a returning viewer is asked to consent again, or
// a new viewer is let into the app with no decision on record.

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/consent_gate.dart';

void main() {
  bool gate({
    bool onboardingCompleted = false,
    bool hasConsentRecord = false,
  }) =>
      ConsentGate.shouldShowChain(
        onboardingCompleted: onboardingCompleted,
        hasConsentRecord: hasConsentRecord,
      );

  test('a brand new device sees the chain', () {
    expect(gate(), isTrue);
  });

  test('finishing onboarding is enough to skip it', () {
    expect(gate(onboardingCompleted: true), isFalse);
  });

  test('a recorded consent decision is enough to skip it', () {
    expect(gate(hasConsentRecord: true), isFalse);
  });

  // 2026-12-09: a session alone no longer skips it. The app signs itself in
  // anonymously, so on the second launch of a device that never consented
  // there IS a session - and it used to be enough to land on Home with no
  // consent record (emulator run 48254320239). See
  // test/consent_gate_anonymous_session_test.dart for the launch that showed it.
  test('a session alone does not skip it: only a record or finished onboarding',
      () {
    expect(gate(), isTrue);
  });

  test('every combination: the chain shows only with no onboarding and no record',
      () {
    for (final onboarding in [true, false]) {
      for (final consent in [true, false]) {
        final shown = gate(
          onboardingCompleted: onboarding,
          hasConsentRecord: consent,
        );
        final expected = !onboarding && !consent;
        expect(shown, expected,
            reason: 'onboarding=$onboarding consent=$consent');
      }
    }
  });
}
