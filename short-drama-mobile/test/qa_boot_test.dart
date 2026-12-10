// The QA boot switches, and the promise that they are off in a real build.
//
// A QA build is a release build with QA_CAPTURE plus whichever switches the
// dispatch passes. Six emulator runs on 2026-12-08 died on the first-run chain
// - consent, then a five-page carousel - before reaching the screen under test.
// The fix is one decision: a QA boot that names its screen goes straight to the
// shell. These tests hold both halves of it: every switch is off when nothing
// is passed, and the launch decision honours them when it is asked to.
import 'package:drama_now/qa/qa_boot.dart';
import 'package:drama_now/services/consent_gate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no QA defines: every switch is off', () {
    expect(QaBoot.capture, isFalse);
    expect(QaBoot.skipConsent, isFalse);
    expect(QaBoot.skipOnboarding, isFalse);
    expect(QaBoot.startScreen, isEmpty);
    expect(QaBoot.startRoute, isEmpty);
    expect(QaBoot.straightToShell, isFalse);
  });

  test('no QA defines: the first-run chain is still in the way', () {
    expect(
        ConsentGate.firstScreen(
            onboardingCompleted: false,
            hasConsentRecord: false,
            onboardingEnabled: true),
        FirstScreen.consentChain);
    expect(
        ConsentGate.firstScreen(
            onboardingCompleted: false,
            hasConsentRecord: true,
            onboardingEnabled: true),
        FirstScreen.readyToStart,
        reason: 'consent answered, so the carousel is what a fresh install '
            'meets next - the screen that ate four runs');
  });

  test('a QA boot that names its screen goes straight to the shell', () {
    expect(
        ConsentGate.firstScreen(
            onboardingCompleted: false,
            hasConsentRecord: false,
            onboardingEnabled: true,
            qaStraightToShell: true),
        FirstScreen.home,
        reason: 'nothing in the first-run chain may block a boot that named '
            'the screen it wants');
  });

  test('skipping onboarding clears the carousel', () {
    expect(
        ConsentGate.firstScreen(
            onboardingCompleted: false,
            hasConsentRecord: true,
            onboardingEnabled: true,
            qaSkipOnboarding: true),
        FirstScreen.home);
  });

  test('the kill-switch branch is unchanged for a real build', () {
    expect(
        ConsentGate.firstScreen(
            onboardingCompleted: false,
            hasConsentRecord: true,
            onboardingEnabled: false),
        FirstScreen.homeByKillSwitch);
    expect(
        ConsentGate.firstScreen(
            onboardingCompleted: true,
            hasConsentRecord: true,
            onboardingEnabled: true),
        FirstScreen.home);
  });
}
