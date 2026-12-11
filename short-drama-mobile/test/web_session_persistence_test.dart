// The web build lost its session on every document load while keeping the
// onboarding flag. The flag lives in shared_preferences (localStorage in a
// browser); the token pair lived in secure storage, whose browser
// implementation did not come back on the next load. A session is the same
// kind of record as that flag, so on the web it is kept in the same place.
//
// This test proves the reload, not just the write: it saves, forgets the
// in-memory copy the way a reload does, loads again, and expects the session.
import 'package:drama_now/services/api/token_store.dart';
import 'package:drama_now/services/consent_gate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TokenStore.usePreferences = true; // the web path
    TokenStore.instance.debugForgetInMemory();
  });
  tearDown(() {
    TokenStore.usePreferences = false;
    TokenStore.instance.debugForgetInMemory();
  });

  test('a stored session survives a reload on the web', () async {
    await TokenStore.instance.save(
      accessToken: 'access-abc',
      refreshToken: 'refresh-abc',
      webUserId: 'web-user-1',
    );

    // What a document load does to the in-memory copy.
    TokenStore.instance.debugForgetInMemory();
    expect(TokenStore.instance.accessToken, isNull,
        reason: 'the in-memory copy was not cleared, so this proves nothing');

    await TokenStore.instance.load();
    expect(TokenStore.instance.accessToken, 'access-abc',
        reason: 'the session did not survive the reload: a signed-in viewer '
            'is back at the consent screen');
    expect(TokenStore.instance.refreshToken, 'refresh-abc');
    expect(TokenStore.instance.webUserId, 'web-user-1');
  });

  test('clear() removes the stored session too', () async {
    await TokenStore.instance.save(
      accessToken: 'a',
      refreshToken: 'r',
      webUserId: 'u',
    );
    await TokenStore.instance.clear();
    TokenStore.instance.debugForgetInMemory();
    await TokenStore.instance.load();
    expect(TokenStore.instance.refreshToken, isNull,
        reason: 'a cleared session came back on the next load');
  });

  group('consent is a gate on entry, decided once from the two records', () {
    test('a fresh install with no consent record cannot reach guest or sign in',
        () {
      final first = ConsentGate.firstScreen(
        onboardingCompleted: false,
        hasConsentRecord: false,
        onboardingEnabled: true,
      );
      expect(first, FirstScreen.consentChain,
          reason: 'a fresh install can reach guest or sign-in without consent');

      // The remote kill-switch may skip onboarding copy. It may not skip
      // consent, which is why this is asserted with the switch off as well.
      final killed = ConsentGate.firstScreen(
        onboardingCompleted: false,
        hasConsentRecord: false,
        onboardingEnabled: false,
      );
      expect(killed, FirstScreen.consentChain,
          reason: 'the kill-switch let a viewer into the app with no consent');
    });

    test('the consent screen is never pushed again after a session exists', () {
      // The second push: finishing onboarding used to detour to consent on
      // "no record" alone, which is how a signed-in viewer ended up parked on
      // a screen that already knew they had a session.
      expect(
          ConsentGate.shouldDetourToConsent(
              hasConsentRecord: false, hasSession: true),
          isFalse,
          reason: 'a session with no consent record was sent back through the '
              'consent chain');
      expect(
          ConsentGate.shouldDetourToConsent(
              hasConsentRecord: false, hasSession: false),
          isTrue,
          reason: 'a viewer with no consent and no session skipped consent');
      expect(
          ConsentGate.shouldDetourToConsent(
              hasConsentRecord: true, hasSession: false),
          isFalse);
      expect(
          ConsentGate.shouldDetourToConsent(
              hasConsentRecord: true, hasSession: true),
          isFalse);
    });

    test('finished onboarding with no consent record lands on home, and the '
        'chain does not come back', () {
      // Onboarding only completes after the chain, so this is a device that
      // answered the chain and lost the record, not a device that never saw
      // it. The record still keeps collection off; it does not re-run the
      // chain on a viewer who has already onboarded.
      final first = ConsentGate.firstScreen(
        onboardingCompleted: true,
        hasConsentRecord: false,
        onboardingEnabled: true,
      );
      expect(first, FirstScreen.home,
          reason: 'an onboarded viewer was sent back through the chain');
    });
  });
}
