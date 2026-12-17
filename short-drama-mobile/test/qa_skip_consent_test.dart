// The consent gate must be present in every build that does not ask for the
// QA bypass.
//
// `QA_SKIP_CONSENT` exists because the emulator harness cannot answer the
// first-run consent screen: three QA runs tonight landed on it and every tap
// after that was spent on the wrong screen. A bypass that can drift on is worse
// than a night of failed taps, so the default is asserted here rather than
// trusted: no define, real gate.
import 'package:drama_now/services/consent_gate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a build that does not pass QA_SKIP_CONSENT keeps the real gate', () {
    expect(ConsentGate.qaSkipConsent, isFalse,
        reason: 'QA_SKIP_CONSENT is a QA-only dart-define; a normal build and '
            'a store build must not carry it');

    // A fresh install: no onboarding, no consent record, no session.
    expect(
        ConsentGate.shouldShowChain(
            onboardingCompleted: false, hasConsentRecord: false),
        isTrue,
        reason: 'the launch chain must still show');
    expect(
        ConsentGate.shouldDetourToConsent(
            hasConsentRecord: false, hasSession: false),
        isTrue,
        reason: 'finishing onboarding with no consent record must still detour');
    expect(
        ConsentGate.firstScreen(
            onboardingCompleted: false,
            hasConsentRecord: false,
            onboardingEnabled: true),
        FirstScreen.consentChain);
  });

  test('a recorded decision or a stored session still skips the chain', () {
    expect(
        ConsentGate.shouldDetourToConsent(
            hasConsentRecord: true, hasSession: false),
        isFalse);
    expect(
        ConsentGate.shouldDetourToConsent(
            hasConsentRecord: false, hasSession: true),
        isFalse);
    expect(
        ConsentGate.shouldShowChain(
            onboardingCompleted: true, hasConsentRecord: false),
        isFalse);
  });
}
