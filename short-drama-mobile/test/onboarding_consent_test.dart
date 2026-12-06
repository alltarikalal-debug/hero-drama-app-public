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
    bool hasSession = false,
  }) =>
      ConsentGate.shouldShowChain(
        onboardingCompleted: onboardingCompleted,
        hasConsentRecord: hasConsentRecord,
        hasSession: hasSession,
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

  test('a session to restore is enough to skip it', () {
    expect(gate(hasSession: true), isFalse);
  });

  test('every combination with any one signal set skips it', () {
    for (final onboarding in [true, false]) {
      for (final consent in [true, false]) {
        for (final session in [true, false]) {
          final shown = gate(
            onboardingCompleted: onboarding,
            hasConsentRecord: consent,
            hasSession: session,
          );
          final expected = !onboarding && !consent && !session;
          expect(shown, expected,
              reason: 'onboarding=$onboarding consent=$consent '
                  'session=$session');
        }
      }
    }
  });
}
