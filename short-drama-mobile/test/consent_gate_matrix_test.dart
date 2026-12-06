// The first screen a launch shows, as a matrix.
//
// 2026-12-05, acceptance emulator: the splash logged
//   splash: route inputs onboarding=false onboardingEnabled=false rcInitialized=true
// and went to /home 46 ms later. show_ready_to_start had resolved false, so
// the onboarding kill-switch fired, and every fresh install skipped the
// consent chain entirely - no Getting Started, no Privacy Consent, no
// decision recorded, and a viewer using the app who never agreed to anything.
//
// The rule: a remote flag may skip onboarding copy; it may not skip a viewer's
// consent. ConsentGate.firstScreen is the single decision the splash uses.
import 'package:drama_now/services/consent_gate.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no consent record and no session shows the chain, kill-switch or not',
      () {
    for (final enabled in [true, false]) {
      expect(
        ConsentGate.firstScreen(
          onboardingCompleted: false,
          hasConsentRecord: false,
          hasSession: false,
          onboardingEnabled: enabled,
        ),
        FirstScreen.consentChain,
        reason: 'onboardingEnabled=$enabled must not skip consent',
      );
    }
  });

  test('the kill-switch still skips onboarding once consent is on record', () {
    expect(
      ConsentGate.firstScreen(
        onboardingCompleted: false,
        hasConsentRecord: true,
        hasSession: false,
        onboardingEnabled: false,
      ),
      FirstScreen.homeByKillSwitch,
    );
    expect(
      ConsentGate.firstScreen(
        onboardingCompleted: false,
        hasConsentRecord: true,
        hasSession: false,
        onboardingEnabled: true,
      ),
      FirstScreen.readyToStart,
    );
  });

  test('a stored session is not asked for consent again', () {
    expect(
      ConsentGate.firstScreen(
        onboardingCompleted: false,
        hasConsentRecord: false,
        hasSession: true,
        onboardingEnabled: true,
      ),
      FirstScreen.readyToStart,
    );
    expect(
      ConsentGate.firstScreen(
        onboardingCompleted: false,
        hasConsentRecord: false,
        hasSession: true,
        onboardingEnabled: false,
      ),
      FirstScreen.homeByKillSwitch,
    );
  });

  test('a returning viewer goes home', () {
    for (final consent in [true, false]) {
      for (final session in [true, false]) {
        expect(
          ConsentGate.firstScreen(
            onboardingCompleted: true,
            hasConsentRecord: consent,
            hasSession: session,
            onboardingEnabled: false,
          ),
          FirstScreen.home,
        );
      }
    }
  });

  test('the splash asks ConsentGate.firstScreen before it acts on the switch',
      () {
    // The decision has to be the one the splash uses: a fix in ConsentGate that
    // the splash does not call would leave the defect in place.
    final src = File('lib/presentation/splash_screen/splash_screen.dart')
        .readAsStringSync()
        .replaceAll(RegExp(r'\s+'), '');
    final decision = src.indexOf('ConsentGate.firstScreen(');
    final chain = src.indexOf('FirstScreen.consentChain');
    final killSwitch = src.indexOf('FirstScreen.homeByKillSwitch');
    expect(decision, greaterThan(-1), reason: 'the splash does not use the decision');
    expect(chain, greaterThan(decision));
    expect(killSwitch, greaterThan(chain),
        reason: 'the consent branch must come before the kill-switch branch');
  });
}
